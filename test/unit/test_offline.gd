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
