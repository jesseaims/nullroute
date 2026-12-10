extends GutTest

const RIGS: Dictionary = {"alpha": true, "beta": true}


func _totals(effects: Array) -> EffectTotals:
	var lists: Array[Array] = [effects]
	return Effects.aggregate(lists)


func test_defaults_are_neutral() -> void:
	var t := EffectTotals.new()
	assert_eq(t.global_mult, 1.0)
	assert_eq(t.gen_multiplier("alpha"), 1.0)
	assert_eq(t.cost_multiplier("alpha"), 1.0)
	assert_eq(t.tap_mult, 1.0)


func test_multiplicative_types_stack_by_product() -> void:
	var t: EffectTotals = _totals(
		[
			{"type": "gen_mult", "target": "alpha", "factor": 2},
			{"type": "gen_mult", "target": "alpha", "factor": 3},
			{"type": "global_mult", "factor": 1.5},
			{"type": "global_mult", "factor": 2},
			{"type": "tap_mult", "factor": 3},
			{"type": "event_interval_mult", "factor": 0.85},
			{"type": "event_reward_mult", "factor": 2},
			{"type": "overclock_cooldown_mult", "factor": 0.5},
			{"type": "op_reward_mult", "factor": 1.5},
		]
	)
	assert_almost_eq(t.gen_multiplier("alpha"), 6.0, 1e-12)
	assert_almost_eq(t.gen_multiplier("beta"), 1.0, 1e-12)
	assert_almost_eq(t.global_mult, 3.0, 1e-12)
	assert_almost_eq(t.tap_mult, 3.0, 1e-12)
	assert_almost_eq(t.event_interval_mult, 0.85, 1e-12)
	assert_almost_eq(t.event_reward_mult, 2.0, 1e-12)
	assert_almost_eq(t.overclock_cooldown_mult, 0.5, 1e-12)
	assert_almost_eq(t.op_reward_mult, 1.5, 1e-12)


func test_additive_types_stack_by_sum() -> void:
	var t: EffectTotals = _totals(
		[
			{"type": "global_add", "amount": 0.1},
			{"type": "global_add", "amount": 0.25},
			{"type": "tap_add", "amount": 1},
			{"type": "tap_add", "amount": 2},
			{"type": "tap_rate_pct", "pct": 5},
			{"type": "offline_cap_hours", "hours": 4},
			{"type": "offline_efficiency", "add": 0.25},
			{"type": "overclock_power", "add": 1},
			{"type": "overclock_duration", "seconds": 10},
			{"type": "op_slots", "add": 1},
			{"type": "op_slots", "add": 1},
		]
	)
	assert_almost_eq(t.global_add, 0.35, 1e-12)
	assert_almost_eq(t.tap_add, 3.0, 1e-12)
	assert_almost_eq(t.tap_rate_fraction, 0.05, 1e-12)
	assert_almost_eq(t.offline_cap_hours, 4.0, 1e-12)
	assert_almost_eq(t.offline_efficiency, 0.25, 1e-12)
	assert_almost_eq(t.overclock_power, 1.0, 1e-12)
	assert_almost_eq(t.overclock_duration, 10.0, 1e-12)
	assert_eq(t.op_slots, 2)


func test_cost_mult_specific_and_all() -> void:
	var t: EffectTotals = _totals(
		[
			{"type": "cost_mult", "target": "all", "factor": 0.95},
			{"type": "cost_mult", "target": "alpha", "factor": 0.5},
		]
	)
	assert_almost_eq(t.cost_multiplier("alpha"), 0.475, 1e-12)
	assert_almost_eq(t.cost_multiplier("beta"), 0.95, 1e-12)


func test_set_like_types() -> void:
	var t: EffectTotals = _totals(
		[
			{"type": "auto_buy", "target": "alpha"},
			{"type": "unlock", "feature": "bulk_max_default"},
			{"type": "synergy", "target": "beta", "source": "alpha", "pct": 1},
		]
	)
	assert_true(t.auto_buy.has("alpha"))
	assert_true(t.unlocks.has("bulk_max_default"))
	assert_eq(t.synergies.size(), 1)
	assert_almost_eq(float(t.synergies[0]["fraction"]), 0.01, 1e-12)


func test_aggregate_order_does_not_matter() -> void:
	var a: Array = [{"type": "global_mult", "factor": 2}, {"type": "global_mult", "factor": 3}]
	var b: Array = [{"type": "global_mult", "factor": 3}, {"type": "global_mult", "factor": 2}]
	assert_almost_eq(_totals(a).global_mult, _totals(b).global_mult, 1e-12)


func test_duplicate_is_independent() -> void:
	var t: EffectTotals = _totals([{"type": "gen_mult", "target": "alpha", "factor": 2}])
	var copy: EffectTotals = t.duplicate_totals()
	Effects.apply(copy, {"type": "gen_mult", "target": "alpha", "factor": 5})
	assert_almost_eq(t.gen_multiplier("alpha"), 2.0, 1e-12)
	assert_almost_eq(copy.gen_multiplier("alpha"), 10.0, 1e-12)


func test_every_schema_type_is_applied() -> void:
	for type: String in Effects.SCHEMA:
		var effect: Dictionary = {"type": type}
		var params: Dictionary = Effects.SCHEMA[type]
		for param: String in params:
			match str(params[param]):
				"number":
					effect[param] = 2
				"rig", "rig_or_all":
					effect[param] = "alpha"
				_:
					effect[param] = "feature_x"
		assert_eq(Effects.validate(effect, RIGS, "t").size(), 0, type)
		var neutral := EffectTotals.new()
		var applied: EffectTotals = _totals([effect])
		assert_ne(_fingerprint(applied), _fingerprint(neutral), "%s has no effect" % type)


func test_validate_rejects_bad_effects() -> void:
	assert_gt(Effects.validate("nope", RIGS, "t").size(), 0)
	assert_gt(Effects.validate({"type": "teleport"}, RIGS, "t").size(), 0)
	assert_gt(Effects.validate({"type": "global_mult"}, RIGS, "t").size(), 0)
	assert_gt(Effects.validate({"type": "global_mult", "factor": 0}, RIGS, "t").size(), 0)
	assert_gt(Effects.validate({"type": "global_mult", "factor": "2"}, RIGS, "t").size(), 0)
	var bad_rig: Dictionary = {"type": "gen_mult", "target": "gamma", "factor": 2}
	assert_gt(Effects.validate(bad_rig, RIGS, "t").size(), 0)
	var extra: Dictionary = {"type": "global_mult", "factor": 2, "oops": 1}
	assert_gt(Effects.validate(extra, RIGS, "t").size(), 0)
	var all_ok: Dictionary = {"type": "cost_mult", "target": "all", "factor": 0.9}
	assert_eq(Effects.validate(all_ok, RIGS, "t").size(), 0)


func _fingerprint(t: EffectTotals) -> String:
	return var_to_str(
		[
			t.gen_mult,
			t.global_mult,
			t.global_add,
			t.tap_add,
			t.tap_mult,
			t.tap_rate_fraction,
			t.cost_mult,
			t.cost_mult_all,
			t.offline_cap_hours,
			t.offline_efficiency,
			t.event_interval_mult,
			t.event_reward_mult,
			t.overclock_power,
			t.overclock_duration,
			t.overclock_cooldown_mult,
			t.auto_buy,
			t.op_slots,
			t.op_reward_mult,
			t.unlocks,
			t.synergies,
			t.zd_gain_mult,
		]
	)
