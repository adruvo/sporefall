class_name DishLayout
extends RefCounted
## Places nutrient nodes, rival colonies and antibiotic discs for one run from a DishSpec
## and a seeded generator. Pure: the same spec and seed give the same dish.

const SMALL_RADIUS: float = 2.2
const MEDIUM_RADIUS: float = 3.2
const LARGE_RADIUS: float = 4.4
const CRYSTAL_RADIUS: float = 5.6
const SMALL_VALUE: float = 5.0
const MEDIUM_VALUE: float = 12.0
const LARGE_VALUE: float = 30.0
const CRYSTAL_VALUE: float = 80.0
const EDGE_MARGIN: float = 7.0
const ATTEMPTS: int = 40


static func build(spec: DishSpec, extra_nutrients: int, rng: SimRng) -> DishContent:
	var content: DishContent = DishContent.new()
	# Threats first: they need the most room and sit away from the middle.
	for index: int in spec.antibiotics:
		var spot: Vector2 = _free_spot(content, rng, spec.antibiotic_radius + 5.0, 30.0, 70.0)
		content.add_antibiotic(spot.x, spot.y, spec.antibiotic_radius)
	for index: int in spec.rivals:
		var spot: Vector2 = _free_spot(content, rng, spec.rival_radius + 9.0, 34.0, 72.0)
		content.add_rival(spot.x, spot.y, spec.rival_radius)
	_add_nodes(content, rng, spec.crystals, CRYSTAL_RADIUS, CRYSTAL_VALUE, 50.0)
	_add_nodes(content, rng, spec.nutrients_large, LARGE_RADIUS, LARGE_VALUE, 30.0)
	_add_nodes(content, rng, spec.nutrients_medium, MEDIUM_RADIUS, MEDIUM_VALUE, 0.0)
	_add_nodes(
		content,
		rng,
		spec.nutrients_small + maxi(extra_nutrients, 0),
		SMALL_RADIUS,
		SMALL_VALUE,
		0.0
	)
	return content


static func _add_nodes(
	content: DishContent, rng: SimRng, count: int, radius: float, value: float, min_ring: float
) -> void:
	var outer: float = DishGrid.RADIUS - EDGE_MARGIN
	for index: int in count:
		var spot: Vector2 = _free_spot(content, rng, radius + 4.0, min_ring, outer)
		content.add_node(spot.x, spot.y, radius, value)


## A point between two rings around the center that keeps clear of everything placed so
## far. After ATTEMPTS tries the last candidate is used, a crowded dish is still valid.
static func _free_spot(
	content: DishContent, rng: SimRng, clearance: float, ring_from: float, ring_to: float
) -> Vector2:
	var spot: Vector2 = Vector2(DishGrid.CENTER, DishGrid.CENTER)
	for attempt: int in ATTEMPTS:
		var angle: float = rng.range_float(0.0, TAU)
		# Square root keeps the density even over the ring area.
		var share: float = sqrt(rng.next_float())
		var distance: float = lerpf(ring_from, ring_to, share)
		spot = Vector2(
			DishGrid.CENTER + cos(angle) * distance, DishGrid.CENTER + sin(angle) * distance
		)
		if _is_free(content, spot, clearance):
			return spot
	return spot


static func _is_free(content: DishContent, spot: Vector2, clearance: float) -> bool:
	for index: int in content.node_count():
		var other: Vector2 = Vector2(content.node_x[index], content.node_y[index])
		if spot.distance_to(other) < clearance + content.node_radius[index]:
			return false
	for index: int in content.rival_count():
		var other: Vector2 = Vector2(content.rival_x[index], content.rival_y[index])
		if spot.distance_to(other) < clearance + content.rival_radius[index] + 6.0:
			return false
	for index: int in content.antibiotic_count():
		var other: Vector2 = Vector2(content.antibiotic_x[index], content.antibiotic_y[index])
		if spot.distance_to(other) < clearance + content.antibiotic_radius[index]:
			return false
	return true
