extends GdUnitTestSuite


func test_web_has_about_thirty_six_well_formed_nodes() -> void:
	var defs: Array[MutationDef] = MutationDefs.all()
	assert_int(defs.size()).is_between(34, 40)
	var ids: Dictionary[String, bool] = {}
	var rules: int = 0
	var spots: Array[Vector2] = []
	for def: MutationDef in defs:
		assert_bool(ids.has(def.id)).override_failure_message("duplicate " + def.id).is_false()
		ids[def.id] = true
		assert_int(def.max_level).is_between(1, 3)
		assert_int(def.cost).is_greater(0)
		assert_str(def.name_key()).is_equal("MUT_%s_NAME" % def.id.to_upper())
		assert_str(def.description_key()).is_equal("MUT_%s_DESC" % def.id.to_upper())
		if def.is_rule():
			rules += 1
			assert_int(def.max_level).is_equal(1)
		else:
			assert_float(def.step).is_greater(0.0)
		var angle: float = TAU * float(def.arm) / 5.0 + def.offset
		spots.append(Vector2.RIGHT.rotated(angle) * def.ring)
	assert_int(rules).is_greater_equal(10)
	for def: MutationDef in defs:
		for link: String in def.links:
			assert_object(MutationDefs.by_id(link)).is_not_null()
	# No two nodes sit on top of each other in the web.
	for a: int in spots.size():
		for b: int in range(a + 1, spots.size()):
			assert_float(spots[a].distance_to(spots[b])).is_greater(0.75)
	assert_object(MutationDefs.by_id("nope")).is_null()


func test_cost_grows_per_level_and_ends_at_the_top() -> void:
	var vigor: MutationDef = MutationDefs.by_id("vigor")
	var first: int = MutationRules.cost_of(vigor, 0)
	var second: int = MutationRules.cost_of(vigor, 1)
	assert_int(first).is_equal(roundi(MutationRules.COST_SCALE * float(vigor.cost)))
	assert_int(second).is_greater(first)
	assert_int(MutationRules.cost_of(vigor, vigor.max_level)).is_equal(0)


func test_outer_rings_cost_more_and_the_cheapest_level_is_found() -> void:
	var pace: MutationDef = MutationDefs.by_id("pace")
	assert_int(MutationRules.cost_of(pace, 0)).is_equal(
		roundi(MutationRules.COST_SCALE * MutationRules.RING_COST * float(pace.cost))
	)
	assert_str(MutationRules.cheapest({}, 0).id).is_equal("vigor")
	var levels: Dictionary[String, int] = {}
	for def: MutationDef in MutationDefs.all():
		levels[def.id] = def.max_level
	assert_object(MutationRules.cheapest(levels, 1)).is_null()


func test_reachability_follows_the_links() -> void:
	var pace: MutationDef = MutationDefs.by_id("pace")
	var vigor: MutationDef = MutationDefs.by_id("vigor")
	var dark: MutationDef = MutationDefs.by_id("dark")
	var none: Dictionary[String, int] = {}
	assert_bool(MutationRules.is_reachable(vigor, none)).is_true()
	assert_bool(MutationRules.is_reachable(pace, none)).is_false()
	assert_bool(MutationRules.can_buy(pace, none, 99999, 0)).is_false()
	var some: Dictionary[String, int] = {"vigor": 1, "fork": 1}
	assert_bool(MutationRules.can_buy(pace, some, 99999, 0)).is_true()
	assert_bool(MutationRules.can_buy(pace, some, 1, 0)).is_false()
	assert_bool(MutationRules.is_unlocked(dark, some, 0)).is_false()
	assert_bool(MutationRules.is_unlocked(dark, some, 1)).is_true()
	var maxed: Dictionary[String, int] = {"vigor": 3}
	assert_bool(MutationRules.can_buy(vigor, maxed, 99999, 0)).is_false()
	assert_int(MutationRules.level_of(maxed, "vigor")).is_equal(3)
	assert_int(MutationRules.level_of(maxed, "pace")).is_equal(0)


func test_effect_text_per_unit() -> void:
	assert_str(MutationRules.effect_text(MutationDefs.by_id("vigor"), 2)).is_equal("+70%")
	assert_str(MutationRules.effect_text(MutationDefs.by_id("tips"), 1)).is_equal("+5")
	assert_str(MutationRules.effect_text(MutationDefs.by_id("time"), 2)).is_equal("+10 s")
	assert_str(MutationRules.effect_text(MutationDefs.by_id("chain"), 1)).is_equal("")


func test_params_change_with_every_node() -> void:
	var base: RunParams = MutationRules.params({})
	assert_bool(base.rule_chain or base.rule_toxin or base.rule_twin or base.rule_dark).is_false()
	var all: Dictionary[String, int] = {}
	for def: MutationDef in MutationDefs.all():
		all[def.id] = def.max_level
	var top: RunParams = MutationRules.params(all)
	assert_float(top.tip_life).is_greater(base.tip_life)
	assert_float(top.tip_speed).is_greater(base.tip_speed)
	assert_float(top.spread_base).is_greater(base.spread_base)
	assert_float(top.spread_per_thousand).is_greater(base.spread_per_thousand * 2.0)
	assert_float(top.spread_cap).is_greater(base.spread_cap)
	assert_int(top.max_tips).is_equal(base.max_tips + 26)
	assert_float(top.branch_angle).is_less(base.branch_angle)
	assert_float(top.nutrient_mult).is_equal_approx(1.9, 0.001)
	assert_int(top.nutrient_sprouts).is_equal(base.nutrient_sprouts + 4)
	assert_int(top.combo_window).is_greater(base.combo_window)
	assert_float(top.combo_step).is_greater(base.combo_step)
	assert_int(top.extra_nutrients).is_equal(6)
	assert_int(top.burst_spores).is_equal(base.burst_spores + 3)
	assert_float(top.burst_range).is_greater(base.burst_range)
	assert_int(top.burst_cooldown).is_less(base.burst_cooldown)
	assert_float(top.burst_keep).is_equal(1.0)
	assert_float(top.sprout_patch).is_greater(base.sprout_patch)
	assert_float(top.food_energy).is_greater(base.food_energy)
	assert_float(top.steer_spread).is_greater(base.steer_spread)
	assert_float(top.attack_power).is_greater(base.attack_power)
	assert_float(top.bounty_mult).is_equal(2.0)
	assert_float(top.energy_max).is_equal(base.energy_max + 90.0)
	assert_float(top.steer_turn).is_greater(base.steer_turn)
	assert_float(top.energy_regen).is_greater(base.energy_regen)
	assert_float(top.prune_feed).is_equal(2.0)
	assert_int(top.run_ticks).is_equal(base.run_ticks + 10 * DishSim.TICKS_PER_SECOND)
	assert_float(top.uv_resist).is_equal_approx(0.6, 0.001)
	assert_float(top.lamp_width).is_equal_approx(0.7, 0.001)
	assert_float(top.shade_width).is_equal_approx(1.8, 0.001)
	assert_float(top.bloom_mult).is_equal_approx(2.2, 0.001)
	assert_int(top.bloom_ticks).is_equal(4 * DishSim.TICKS_PER_SECOND)
	for flag: bool in [
		top.rule_chemotaxis,
		top.rule_chain,
		top.rule_jump,
		top.rule_twin,
		top.rule_toxin,
		top.rule_resist,
		top.rule_symbiosis,
		top.rule_dark,
		top.rule_photo,
		top.rule_ash,
		top.rule_capacitor
	]:
		assert_bool(flag).is_true()


func test_dish_two_has_its_own_mutations_behind_the_wall() -> void:
	var all: Dictionary[String, int] = {}
	for def: MutationDef in MutationDefs.all():
		all[def.id] = 1
	var own: int = 0
	for def: MutationDef in MutationDefs.all():
		if def.dish_required != DishDefs.DISH_UV:
			continue
		own += 1
		var others: Dictionary[String, int] = all.duplicate()
		others.erase(def.id)
		assert_bool(MutationRules.can_buy(def, others, 1 << 30, DishDefs.DISH_AGAR)).is_false()
		assert_bool(MutationRules.can_buy(def, others, 1 << 30, DishDefs.DISH_UV)).is_true()
	assert_int(own).is_greater_equal(8)
