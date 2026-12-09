extends GutTest

var _state: GameState


func before_each() -> void:
	_state = GameState.new()


func test_gen_owned() -> void:
	var c: Dictionary = {"type": "gen_owned", "id": "alpha", "min": 10}
	assert_false(Conditions.evaluate(c, _state))
	_state.generators["alpha"] = 5
	assert_almost_eq(Conditions.progress(c, _state), 0.5, 1e-12)
	_state.generators["alpha"] = 10
	assert_true(Conditions.evaluate(c, _state))


func test_lifetime_hashes_uses_bignum() -> void:
	var c: Dictionary = {"type": "lifetime_hashes", "min": "1e100"}
	_state.lifetime_hashes = BigNum.from_string("5e99")
	assert_almost_eq(Conditions.progress(c, _state), 0.5, 1e-9)
	_state.lifetime_hashes = BigNum.from_string("2e100")
	assert_true(Conditions.evaluate(c, _state))


func test_owned_sets() -> void:
	assert_false(Conditions.evaluate({"type": "upgrade_owned", "id": "u1"}, _state))
	_state.upgrades["u1"] = true
	assert_true(Conditions.evaluate({"type": "upgrade_owned", "id": "u1"}, _state))
	_state.exploits["bf_01"] = true
	assert_true(Conditions.evaluate({"type": "exploit_owned", "id": "bf_01"}, _state))


func test_counters() -> void:
	_state.taps_total = 10
	_state.events_caught = 3
	_state.operations_done = 2
	_state.prestiges = 1
	_state.playtime_s = 30.0
	_state.offline_hours_max = 24.0
	assert_true(Conditions.evaluate({"type": "taps_total", "min": 10}, _state))
	assert_false(Conditions.evaluate({"type": "events_caught", "min": 4}, _state))
	assert_true(Conditions.evaluate({"type": "operations_done", "min": 2}, _state))
	assert_true(Conditions.evaluate({"type": "prestiges", "min": 1}, _state))
	assert_almost_eq(Conditions.progress({"type": "playtime_s", "min": 60}, _state), 0.5, 1e-12)
	assert_true(Conditions.evaluate({"type": "offline_hours_max", "min": 24}, _state))


func test_custom_predicates() -> void:
	var c: Dictionary = {"type": "custom", "name": "always"}
	assert_false(Conditions.evaluate(c, _state), "unknown predicate is false")
	var custom: Dictionary[String, Callable] = {"always": func(_s: GameState) -> bool: return true}
	assert_true(Conditions.evaluate(c, _state, custom))


func test_unknown_type_is_false() -> void:
	assert_false(Conditions.evaluate({"type": "moon_phase"}, _state))


func test_all_met_and_min_progress() -> void:
	var list: Array[Dictionary] = [
		{"type": "taps_total", "min": 10}, {"type": "gen_owned", "id": "alpha", "min": 4}
	]
	_state.taps_total = 10
	_state.generators["alpha"] = 1
	assert_false(Conditions.all_met(list, _state))
	assert_almost_eq(Conditions.min_progress(list, _state), 0.25, 1e-12)
	_state.generators["alpha"] = 4
	assert_true(Conditions.all_met(list, _state))
	var empty: Array[Dictionary] = []
	assert_true(Conditions.all_met(empty, _state))


func test_validate() -> void:
	var ids: Dictionary = {"rig": {"alpha": true}, "upgrade": {"u1": true}}
	var ok: Dictionary = {"type": "gen_owned", "id": "alpha", "min": 1}
	assert_eq(Conditions.validate(ok, ids, "t").size(), 0)
	assert_gt(
		Conditions.validate({"type": "gen_owned", "id": "zeta", "min": 1}, ids, "t").size(), 0
	)
	assert_gt(Conditions.validate({"type": "lifetime_hashes", "min": 5}, ids, "t").size(), 0)
	assert_gt(Conditions.validate({"type": "upgrade_owned", "id": "nope"}, ids, "t").size(), 0)
	assert_gt(Conditions.validate({"type": "taps_total", "min": -1}, ids, "t").size(), 0)
	assert_gt(Conditions.validate({"type": "wat"}, ids, "t").size(), 0)
	assert_gt(Conditions.validate(42, ids, "t").size(), 0)
