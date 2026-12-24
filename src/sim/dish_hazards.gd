class_name DishHazards
extends RefCounted
## The rule and the enemy of every dish in one place: lamp, frost, current, virus and the
## power lines they hang on in the lab. DishSim steps it once per tick; a dish only has the
## parts its spec asks for, the others answer with a cheap no.

const LEGION_SPORES: int = 10
## Extra reach of a burst against swimmers and sick growth.
const BURST_CLEAN: float = 4.5
const CURE_SPORES: int = 2
const CURE_BIOMASS: float = 8.0
const BARB_SPORES: int = 2
## Radius of the patch a heavy spore lands as.
const MORTAR_PATCH: float = 8.5
const AIM_TRIES: int = 24
const ICE_RINGS: int = 9
const ICE_RAYS: int = 20
## Hostile cells that a heavy spore has to break to count as a hit.
const MORTAR_BREAKS: int = 12
## Share of a power line that a heavy spore eats at its socket.
const MORTAR_GNAW: float = 0.5

var chamber: UvChamber
var frost: FrostField
var stream: StreamField
var virus: VirusFront
var lines: PowerLines
## Who of the machines works when.
var shifts: LabShifts
## What the lab drops on a strong colony.
var drops: StrainDrops

var _rng: SimRng
var _events: SimEvents


func _init(
	grid: DishGrid,
	spec: DishSpec,
	params: RunParams,
	content: DishContent,
	rng: SimRng,
	events: SimEvents
) -> void:
	_rng = rng
	chamber = UvChamber.new(grid, spec, params, content, rng, events)
	frost = FrostField.new(grid, spec, params, rng, events)
	stream = StreamField.new(grid, spec, params, content, rng, events)
	virus = VirusFront.new(grid, spec, params, rng, events)
	lines = PowerLines.new(grid, spec, params, rng, events)
	drops = StrainDrops.new(grid, spec, rng, events)
	shifts = LabShifts.new(spec.power_lines, rng)
	_events = events
	if shifts.is_active():
		_hand_over(0)


func step(sim: DishSim) -> void:
	var front: CellQueue = sim.mat.front
	# The more of the dish is taken, the harder its enemy works.
	var pressure: float = 1.0 + sim.spec.answer * sim.grid.coverage()
	chamber.pressure = pressure
	frost.pressure = pressure
	stream.pressure = pressure
	virus.pressure = pressure
	if sim.params.surge_wakes and sim.pruner.surge > 0.0:
		sim.drive.wake(1.0)
	_step_shifts(sim)
	var busy: bool = chamber.flash_tick >= 0 or virus.mark_tick >= 0 or shifts.current >= 0
	busy = busy or sim.stand.is_active()
	drops.step(sim.ticks, busy, sim.threats)
	_step_chamber(sim, front)
	frost.step(sim.ticks, front)
	_step_stream(sim, front)
	virus.step(sim.ticks, front)
	sim.gain_energy(virus.energy)
	sim.biomass += virus.biomass
	var machine: int = lines.step(sim.ticks)
	if machine >= 0:
		_cut_power(sim, machine)


## The last stand of the lab: no machine has a shift any more (StandRestart).
func stop_shifts(tick: int) -> void:
	shifts.stop()
	_hand_over(tick)


## The randomness of everything the dish does.
func rng() -> SimRng:
	return _rng


## The machines of the lab take turns. A strain on the dish or in the air holds the next one
## back.
func _step_shifts(sim: DishSim) -> void:
	if not shifts.is_active():
		return
	var change: LabShifts.Change = shifts.step(drops.is_marked() or sim.threats.strains_alive > 0)
	if change == LabShifts.Change.NONE:
		return
	var machine: int = shifts.current if shifts.current >= 0 else shifts.coming
	if change != LabShifts.Change.ANNOUNCED:
		_hand_over(sim.ticks)
	if machine >= 0:
		var at: Vector2 = lines.socket(machine)
		_events.add(SimEvents.Kind.SHIFT, at.x, at.y, float(machine), float(change))


## Gives the power to the machine whose shift it is and takes it from the others.
func _hand_over(tick: int) -> void:
	chamber.set_power(shifts.current == PowerLines.Machine.LAMP)
	frost.set_power(shifts.current == PowerLines.Machine.COOLING, tick)
	virus.set_power(shifts.current == PowerLines.Machine.INJECTOR)


## Called for a cut, before the cells are gone. Swimmers under the blade die.
func slash(sim: DishSim, from: Vector2, to: Vector2) -> void:
	_reward_hits(sim, stream.strike(from, to, StreamField.HIT_RADIUS * sim.params.blade, sim.ticks))
	sim.stand.slash(sim, from, to)
	if from == to:
		return
	var freed: PackedInt32Array = sim.threats.sever(from, to, Pruner.BLADE * sim.params.blade)
	if freed.is_empty():
		return
	for cell: int in freed:
		sim.wake_around(cell)
	sim.biomass += float(freed.size()) * DishThreats.RIVAL_FOOD * 0.5
	var middle: Vector2 = (from + to) * 0.5
	sim.events.add(SimEvents.Kind.SEVER, middle.x, middle.y, float(freed.size()))


## Called for a burst, before the patch is gone. Returns how many extra spores it throws.
func blast(sim: DishSim, x: float, y: float) -> int:
	var spot: Vector2 = Vector2(x, y)
	var answers: int = sim.stand.answers()
	var extra: int = sim.stand.blast(sim, x, y)
	if chamber.in_flash(x, y):
		# Out just in time: the patch was lost anyway, so it throws everything it has.
		extra += UvChamber.ESCAPE_SPORES
		sim.biomass += UvChamber.ESCAPE_BIOMASS
		sim.events.add(SimEvents.Kind.ESCAPE, x, y, UvChamber.ESCAPE_BIOMASS)
	var stores: Vector2 = sim.stores.open_near(spot, sim.params.burst_radius)
	if stores.x > 0.0:
		extra += mini(int(stores.x) * FoodStores.SPORES, FoodStores.MOST_SPORES)
		sim.biomass += stores.y
		sim.events.add(SimEvents.Kind.STORE, x, y, stores.y)
	extra += _clean(sim, x, y, sim.params.burst_radius)
	# Whatever answered a blow has hit something.
	return maxi(extra, int(sim.stand.answers() > answers))


## Called where the heavy spore of a mortar comes down. It does what a burst does to the enemies
## of the dish, in the whole patch it lands as, and a hit reloads the mortar.
## broken is how many hostile cells it took. Returns whether that is a hit.
func crash(sim: DishSim, at: Vector2, broken: int = 0) -> bool:
	var answers: int = sim.stand.answers()
	var hits: int = sim.stand.crash(sim, at)
	var kills: int = stream.kills
	hits += _clean(sim, at.x, at.y, MORTAR_PATCH) + stream.kills - kills
	hits += int(broken >= MORTAR_BREAKS) + sim.stand.answers() - answers
	hits += lines.gnaw(at, MORTAR_PATCH, MORTAR_GNAW)
	if hits > 0:
		var ready: int = sim.ticks + sim.params.cooldown_after(hits)
		sim.burst_ready_tick = mini(sim.burst_ready_tick, ready)
	return hits > 0


## Strains, sick growth, ice and swimmers in reach of a blow. Returns the extra spores.
func _clean(sim: DishSim, x: float, y: float, radius: float) -> int:
	var extra: int = 0
	if drops.catch_at(x, y, radius):
		extra += StrainDrops.CATCH_SPORES
		var prize: float = StrainDrops.CATCH_FOOD * float(sim.spec.dish + 1)
		sim.biomass += prize
		sim.events.add(SimEvents.Kind.CAUGHT, x, y, prize, StrainDrops.MARK_RADIUS)
	var strain: int = sim.threats.strain_near(x, y, radius + StrainDrops.CORE_REACH)
	if strain > 0:
		sim.kill_colony(strain)
	var spot: Vector2 = Vector2(x, y)
	var reach: float = radius + BURST_CLEAN
	if virus.burn_out(x, y, reach) > 0:
		extra += CURE_SPORES
		sim.biomass += CURE_BIOMASS
		sim.events.add(SimEvents.Kind.CURED, x, y, CURE_BIOMASS, reach)
	frost.shatter(x, y, FrostField.SHATTER * sim.params.shatter, sim.mat.front)
	_reward_hits(sim, stream.strike(spot, spot, reach, sim.ticks))
	return extra


## Everything a mortar should be aimed at, the most urgent first: the blows of the last stand,
## what is about to land, strains, swimmers and the cores of rivals.
func dangers(sim: DishSim) -> PackedVector2Array:
	var spots: PackedVector2Array = PackedVector2Array()
	if sim.stand.is_active():
		spots.append_array(sim.stand.assault.heavy_spots(sim))
	if drops.is_marked():
		spots.append(drops.mark_at)
	if virus.mark_tick >= 0:
		spots.append(virus.mark_at)
	for index: int in stream.swimmer_back.size():
		if stream.swimmer_back[index] == 0:
			spots.append(Vector2(stream.swimmer_x[index], stream.swimmer_y[index]))
	for colony: int in range(sim.threats.colony_count(), 0, -1):
		if sim.threats.is_colony_alive(colony) and colony != sim.threats.queen:
			spots.append(sim.threats.core_position(colony))
	if frost.ice_cells > 0:
		_add_ice(sim.grid, spots)
	return spots


## The ice that has come farthest in, on a few lines from the middle to the rim.
func _add_ice(grid: DishGrid, spots: PackedVector2Array) -> void:
	for ring: int in ICE_RINGS:
		for ray: int in ICE_RAYS:
			var reach: float = DishGrid.RADIUS * float(ring + 1) / float(ICE_RINGS + 1)
			var out: Vector2 = Vector2.RIGHT.rotated(TAU * float(ray) / float(ICE_RAYS))
			var spot: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER) + out * reach
			if grid.kind[DishGrid.index_of(spot.x, spot.y)] == DishGrid.ICE:
				spots.append(spot)


## Where a heavy spore from a point does the most: a danger in reach, then a disc, ice or an open
## socket, otherwise the barest ground.
func mortar_target(sim: DishSim, x: float, y: float, reach: float) -> Vector2:
	var from: Vector2 = Vector2(x, y)
	for danger: Vector2 in dangers(sim):
		if danger.distance_to(from) <= reach:
			return danger
	var best: Vector2 = from
	var best_worth: float = -1.0
	for attempt: int in AIM_TRIES:
		var turn: float = TAU * (float(attempt) + _rng.next_float()) / float(AIM_TRIES)
		var out: float = reach * _rng.range_float(0.35, 1.0)
		var spot: Vector2 = from + Vector2.RIGHT.rotated(turn) * out
		if not DishGrid.inside_dish(spot.x, spot.y):
			continue
		var worth: float = 0.0
		for cell: int in sim.grid.cells_in_circle(spot.x, spot.y, MORTAR_PATCH * 0.6):
			match sim.grid.kind[cell]:
				DishGrid.RIVAL:
					worth += 3.0
				DishGrid.ICE, DishGrid.ANTIBIOTIC:
					worth += 2.0
				DishGrid.EMPTY:
					worth += 1.0
		for line: int in lines.count():
			if not lines.is_cut(line) and lines.socket(line).distance_to(spot) < MORTAR_PATCH:
				worth *= 2.0
		if worth > best_worth:
			best_worth = worth
			best = spot
	return best


func _step_chamber(sim: DishSim, front: CellQueue) -> void:
	chamber.step(sim.ticks, front, sim.node_alive)
	for node: int in chamber.opened:
		var at: Vector2 = sim.content.node_position(node)
		for cell: int in sim.grid.cells_in_circle(at.x, at.y, sim.content.node_radius[node]):
			if sim.grid.kind[cell] == DishGrid.MYCELIUM:
				sim.eat_node(node, cell)
				break
	for spot: Vector2 in chamber.ash:
		sim.throw_spore(spot, _rng.range_float(0.0, TAU), _rng.range_float(10.0, 24.0))
		sim.events.add(SimEvents.Kind.JUMP, spot.x, spot.y)
	sim.gain_energy(chamber.energy)
	if sim.params.rule_capacitor and chamber.flash_hits > 0:
		sim.gain_energy(sim.params.energy_max)
		sim.pruner.surge = maxf(sim.pruner.surge, Pruner.MAX_SURGE)


func _step_stream(sim: DishSim, front: CellQueue) -> void:
	if not stream.is_active():
		return
	stream.step(sim.ticks, front)
	var caught: PackedInt32Array = stream.drift(sim.ticks, sim.node_alive)
	for pair: int in range(0, caught.size(), 2):
		sim.eat_node(caught[pair], caught[pair + 1])
	var fresh: int = stream.feed(sim.ticks, sim.node_alive)
	if fresh >= 0:
		sim.node_alive[fresh] = 1
		sim.nodes_left += 1


func _reward_hits(sim: DishSim, spots: PackedVector2Array) -> void:
	for spot: Vector2 in spots:
		sim.biomass += StreamField.SWIMMER_FOOD
		sim.gain_energy(6.0)
		throw_barbs(sim, spot)


## A dead swimmer throws spores, with the mutation for it.
func throw_barbs(sim: DishSim, spot: Vector2) -> void:
	if not sim.params.rule_barbs:
		return
	for spore: int in BARB_SPORES:
		sim.throw_spore(spot, _rng.range_float(0.0, TAU), _rng.range_float(8.0, 22.0))


func _cut_power(sim: DishSim, machine: int) -> void:
	shifts.lose(machine)
	_hand_over(sim.ticks)
	sim.biomass += PowerLines.LINE_FOOD
	sim.ticks_left += sim.params.line_ticks
	if not sim.params.rule_legion:
		return
	var from: Vector2 = lines.socket(machine)
	for spore: int in LEGION_SPORES:
		var turn: float = TAU * float(spore) / float(LEGION_SPORES)
		sim.throw_spore(from, turn, _rng.range_float(16.0, 60.0))
