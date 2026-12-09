extends GutTest
# TestContent: alpha costs 10 (1/s), beta costs 100 (10/s); see test/helpers/test_content.gd.

var _state: GameState
var _sim: Simulation


func before_each() -> void:
	_state = GameState.new()
	_sim = Simulation.new(TestContent.db(), _state)


func _set_hashes(value: float) -> void:
	_state.hashes = BigNum.from_float(value)
	_sim.mark_dirty()
	_sim.tick(1e-9)  # reveals rigs, as any real frame does


func test_rig_payback() -> void:
	var alpha_cost: float = _sim.generator_cost("alpha", 1).to_float()
	var alpha_gain: float = _sim.preview_rate([], "alpha", 1).to_float()
	assert_almost_eq(Advisor.rig_payback_s(_sim, "alpha"), alpha_cost / alpha_gain, 1e-9)


func test_upgrade_without_production_has_infinite_payback() -> void:
	assert_true(is_inf(Advisor.upgrade_payback_s(_sim, "tap_plus2")))
	assert_true(is_inf(Advisor.upgrade_payback_s(_sim, "missing")))


func test_best_payback_rig_only_considers_revealed() -> void:
	_set_hashes(5.0)
	assert_eq(Advisor.best_payback_rig(_sim), "alpha")
	_set_hashes(1e6)
	var expected: String = "alpha"
	if Advisor.rig_payback_s(_sim, "beta") < Advisor.rig_payback_s(_sim, "alpha"):
		expected = "beta"
	assert_eq(Advisor.best_payback_rig(_sim), expected)


func test_quick_buy_empty_when_broke() -> void:
	assert_true(Advisor.quick_buy(_sim).is_empty())


func test_quick_buy_picks_affordable_rig() -> void:
	_set_hashes(10.0)
	var pick: Dictionary = Advisor.quick_buy(_sim)
	assert_eq(pick["kind"], Advisor.KIND_RIG)
	assert_eq(pick["id"], "alpha")


func test_quick_buy_prefers_production_over_tap_upgrades() -> void:
	_set_hashes(9.0)  # alpha (10) unaffordable; tap upgrades (5) affordable but add no rate
	var pick: Dictionary = Advisor.quick_buy(_sim)
	assert_eq(pick["kind"], Advisor.KIND_UPGRADE)
	_set_hashes(12.0)
	assert_eq(Advisor.quick_buy(_sim)["id"], "alpha")


func test_next_goal_and_eta() -> void:
	var goal: Dictionary = Advisor.next_goal(_sim)
	assert_eq(goal["id"], "alpha")
	assert_true(is_inf(float(goal["eta_s"])), "no income yet")
	_state.generators["alpha"] = 2
	_sim.mark_dirty()
	goal = Advisor.next_goal(_sim)
	assert_eq(goal["id"], "beta")
	var rate: float = _sim.rate().to_float()
	var cost: float = (goal["cost"] as BigNum).to_float()
	assert_almost_eq(float(goal["eta_s"]), cost / rate, 1e-6)
	_set_hashes(cost)
	assert_almost_eq(float(Advisor.next_goal(_sim)["eta_s"]), 0.0, 1e-12)


func test_next_goal_empty_when_all_rigs_owned() -> void:
	for gen: GeneratorDef in _sim.content.generators:
		_state.generators[gen.id] = 1
	_sim.mark_dirty()
	assert_true(Advisor.next_goal(_sim).is_empty())


func test_affordable_upgrade_count() -> void:
	assert_eq(Advisor.affordable_upgrade_count(_sim), 0)
	_set_hashes(5.0)
	var expected: int = 0
	for def: UpgradeDef in _sim.content.upgrades:
		if _sim.can_buy_upgrade(def.id):
			expected += 1
	assert_gt(expected, 0)
	assert_eq(Advisor.affordable_upgrade_count(_sim), expected)
