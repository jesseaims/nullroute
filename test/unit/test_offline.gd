extends GutTest

const HOUR: float = 3600.0

var _state: GameState
var _sim: Simulation


func before_each() -> void:
	_state = GameState.new()
	_state.generators["beta"] = 1  # 10 H/s
	_sim = Simulation.new(TestContent.db(), _state)


func _compute(elapsed: float, totals: EffectTotals = EffectTotals.new()) -> Dictionary:
	return Offline.compute(elapsed, BigNum.from_float(10.0), TestContent.db().balance, totals)


func test_gain_below_cap() -> void:
	var report: Dictionary = _compute(HOUR)
	assert_almost_eq((report["gain"] as BigNum).to_float(), 10.0 * HOUR * 0.5, 1e-6)
	assert_false(report["capped"])
	assert_almost_eq(float(report["efficiency"]), 0.5, 1e-12)


func test_gain_is_capped() -> void:
	var report: Dictionary = _compute(10.0 * HOUR)
	assert_true(report["capped"])
	assert_almost_eq(float(report["effective_s"]), 4.0 * HOUR, 1e-6)
	assert_almost_eq((report["gain"] as BigNum).to_float(), 10.0 * 4.0 * HOUR * 0.5, 1e-6)


func test_negative_elapsed_gives_nothing() -> void:
	var report: Dictionary = _compute(-5000.0)
	assert_true((report["gain"] as BigNum).is_zero())
	assert_almost_eq(float(report["elapsed_s"]), 0.0, 1e-12)


func test_huge_elapsed_is_clamped() -> void:
	var report: Dictionary = _compute(1e12)
	assert_almost_eq(float(report["elapsed_s"]), 7.0 * 86400.0, 1e-6)


func test_effects_raise_cap_and_efficiency_up_to_100_percent() -> void:
	var totals := EffectTotals.new()
	totals.offline_cap_hours = 2.0
	totals.offline_efficiency = 0.8
	var report: Dictionary = _compute(100.0 * HOUR, totals)
	assert_almost_eq(float(report["cap_hours"]), 6.0, 1e-12)
	assert_almost_eq(float(report["efficiency"]), 1.0, 1e-12)
	assert_almost_eq((report["gain"] as BigNum).to_float(), 10.0 * 6.0 * HOUR, 1e-6)


func test_idle_rate_excludes_buffs() -> void:
	_sim.add_buff(Buff.new("oc", Buff.KIND_PRODUCTION, 3.0, 20.0))
	assert_almost_eq(_sim.rate().to_float(), 30.0, 1e-9)
	assert_almost_eq(_sim.idle_rate().to_float(), 10.0, 1e-9)


func test_apply_updates_state_and_leaves_buffs_paused() -> void:
	_sim.add_buff(Buff.new("oc", Buff.KIND_PRODUCTION, 3.0, 20.0))
	var report: Dictionary = Offline.apply(_sim, 2.0 * HOUR)
	var expected: float = 10.0 * 2.0 * HOUR * 0.5
	assert_almost_eq((report["gain"] as BigNum).to_float(), expected, 1e-6)
	assert_almost_eq(_state.hashes.to_float(), expected, 1e-6)
	assert_almost_eq(_state.run_hashes.to_float(), expected, 1e-6)
	assert_almost_eq(_state.lifetime_hashes.to_float(), expected, 1e-6)
	assert_almost_eq(_state.offline_hours_max, 2.0, 1e-9)
	assert_almost_eq(_state.buffs[0].remaining_s, 20.0, 1e-12)


func test_offline_hours_max_keeps_the_longest() -> void:
	Offline.apply(_sim, 3.0 * HOUR)
	Offline.apply(_sim, 1.0 * HOUR)
	assert_almost_eq(_state.offline_hours_max, 3.0, 1e-9)


func _cron_sim(alpha_owned: int) -> Simulation:
	var state := GameState.new()
	state.generators["beta"] = 1
	var sim := Simulation.new(TestContent.meta_db(), state)
	state.zero_days = 1
	sim.buy_exploit("x_auto")
	state.generators["alpha"] = alpha_owned
	return sim


func test_without_cron_jobs_nothing_is_bought() -> void:
	var report: Dictionary = Offline.apply(_sim, HOUR)
	assert_eq(int(report["cron_units"]), 0)
	assert_true((report["cron_bought"] as Dictionary).is_empty())


func test_cron_jobs_buy_rigs_while_away() -> void:
	var sim: Simulation = _cron_sim(0)
	var closed_form: float = sim.idle_rate().to_float() * HOUR * 0.5
	var report: Dictionary = Offline.apply(sim, HOUR)
	var units: int = int(report["cron_units"])
	assert_gt(units, 0)
	assert_eq(sim.state.owned("alpha"), units)
	assert_eq((report["cron_bought"] as Dictionary).get("alpha", 0), units)
	assert_eq(sim.state.owned("beta"), 1, "only automated rigs")
	var gain: BigNum = report["gain"]
	assert_gt(gain.to_float(), closed_form, "the rate grows while away")
	assert_true(sim.state.hashes.lt(gain), "the rigs were paid for")
	assert_false(sim.state.hashes.lt(BigNum.zero()))
	assert_true(sim.state.lifetime_hashes.eq(gain))


func test_stepwise_gain_matches_the_closed_form_when_nothing_is_affordable() -> void:
	var sim: Simulation = _cron_sim(60)
	var expected: float = sim.idle_rate().to_float() * (HOUR + 1.0) * 0.5
	var report: Dictionary = Offline.apply(sim, HOUR + 1.0)
	assert_eq(int(report["cron_units"]), 0)
	assert_almost_eq((report["gain"] as BigNum).to_float(), expected, expected * 1e-9)


func test_cron_steps_respect_the_cap() -> void:
	var sim: Simulation = _cron_sim(0)
	var report: Dictionary = Offline.apply(sim, 100.0 * HOUR)
	assert_almost_eq(float(report["effective_s"]), 4.0 * HOUR, 1e-6)
	assert_almost_eq(sim.state.offline_hours_max, 100.0, 1e-9)
	var nothing: Dictionary = Offline.apply(_cron_sim(0), -10.0)
	assert_true((nothing["gain"] as BigNum).is_zero())
	assert_eq(int(nothing["cron_units"]), 0)


func test_cron_step_grows_to_respect_the_step_limit() -> void:
	var balance: Balance = TestContent.db().balance
	assert_almost_eq(Offline.cron_step_s(4.0 * HOUR, balance), 60.0, 1e-9)
	assert_almost_eq(Offline.cron_step_s(24.0 * HOUR, balance), 120.0, 1e-9)
