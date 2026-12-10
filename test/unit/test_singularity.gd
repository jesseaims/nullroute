extends GutTest
## Prestige layer 2 with TestContent: base_zd 100, kf_scale 2, exponent 0.5, kf_unit_bonus 0.1.

const NOW: int = 1765300000

var _sim: Simulation


func before_each() -> void:
	_sim = Simulation.new(TestContent.meta_db(), GameState.new())
	SecretBadges.register(_sim)


func test_kf_gain_formula() -> void:
	var balance: Balance = _sim.content.balance
	assert_eq(Singularity.kf_gain(0, balance), 0)
	assert_eq(Singularity.kf_gain(99, balance), 0, "nothing below base_zd")
	assert_eq(Singularity.kf_gain(100, balance), 2)
	assert_eq(Singularity.kf_gain(224, balance), 2)
	assert_eq(Singularity.kf_gain(225, balance), 3, "exact squares do not lose a point")
	assert_eq(Singularity.kf_gain(400, balance), 4)


func test_next_threshold() -> void:
	assert_eq(Singularity.next_threshold(_sim), 100, "the first fragments need base_zd")
	_sim.state.zd_earned_cycle = 150
	assert_eq(Singularity.next_threshold(_sim), 225)


func test_prestige_counts_the_cycle_and_kernel_multiplies_zero_days() -> void:
	_sim.state.run_hashes = BigNum.from_float(4e12)
	assert_eq(Prestige.gain(_sim), 2)
	_sim.state.kernel_modules["k_zd"] = true
	_sim.mark_dirty()
	assert_eq(Prestige.gain(_sim), 4, "zd_gain_mult x2")
	assert_true(
		Prestige.next_threshold(_sim).approx_eq(BigNum.from_float(6.25e12), 1e-9),
		"5 ZD need (5/2)^2 x base"
	)
	assert_eq(Prestige.perform(_sim, NOW), 4)
	assert_eq(_sim.state.zd_earned_cycle, 4)


func test_unavailable_changes_nothing() -> void:
	_sim.state.zd_earned_cycle = 99
	_sim.state.zero_days = 5
	assert_false(Singularity.can_perform(_sim))
	assert_eq(Singularity.perform(_sim, NOW), 0)
	assert_eq(_sim.state.zero_days, 5)


func test_perform_resets_layer_one_and_keeps_layer_two() -> void:
	var state: GameState = _sim.state
	state.zd_earned_cycle = 225
	state.zero_days = 40
	state.exploits["x_root"] = true
	state.kernel_modules["k_root"] = true
	state.kernel_fragments = 1
	state.generators["alpha"] = 10
	state.run_hashes = BigNum.from_float(5e12)
	state.credits = 9
	state.prestiges = 6
	state.achievements["alpha_1"] = true
	state.flags[Prestige.FLAG_READY_AT] = 12.0
	assert_eq(Singularity.perform(_sim, NOW), 3)
	assert_eq(state.kernel_fragments, 4)
	assert_eq(state.singularities, 1)
	assert_eq(state.zero_days, 0)
	assert_eq(state.zd_earned_cycle, 0)
	assert_true(state.exploits.is_empty())
	assert_true(state.kernel_modules.has("k_root"))
	assert_true(state.generators.is_empty())
	assert_true(state.run_hashes.is_zero())
	assert_eq(state.run_started_at_unix, NOW)
	assert_eq(state.credits, 9)
	assert_eq(state.prestiges, 6, "a Singularity is not a Wipe & Reinstall")
	assert_true(state.achievements.has("alpha_1"))
	assert_false(state.flags.has(Prestige.FLAG_READY_AT))
	assert_true(Singularity.discovered(state))
	var counts: Dictionary = {}
	for layer: Dictionary in state.prestige_layers:
		counts[layer["id"]] = layer["count"]
	assert_eq(counts.get(Singularity.LAYER_ID), 1)


func test_kernel_modules_cost_fragments_and_need_their_parent() -> void:
	var state: GameState = _sim.state
	state.zero_days = 50
	assert_false(_sim.can_buy_exploit("k_root"), "Zero-Days do not buy Kernel modules")
	state.kernel_fragments = 2
	assert_eq(_sim.exploit_status("k_zd"), Simulation.ExploitStatus.LOCKED)
	assert_true(_sim.buy_exploit("k_root"))
	assert_eq(state.kernel_fragments, 1)
	assert_eq(state.zero_days, 50)
	assert_true(state.kernel_modules.has("k_root"))
	assert_false(state.exploits.has("k_root"))
	assert_eq(_sim.exploit_status("k_zd"), Simulation.ExploitStatus.AVAILABLE)
	assert_false(_sim.can_buy_exploit("k_zd"), "costs 2 KF, 1 left")


func test_unspent_fragments_multiply_production() -> void:
	_sim.state.generators["alpha"] = 1
	_sim.mark_dirty()
	var base: float = _sim.rate().to_float()
	_sim.state.kernel_fragments = 5
	_sim.mark_dirty()
	assert_almost_eq(_sim.rate().to_float(), base * 1.5, base * 1e-9)
	_sim.state.kernel_modules["k_root"] = true
	_sim.mark_dirty()
	assert_almost_eq(_sim.rate().to_float(), base * 3.0, base * 1e-9, "module x2 on top")


func test_ready_flag_and_preview() -> void:
	_sim.state.zd_earned_cycle = 150
	_sim.state.kernel_fragments = 1
	Singularity.update_ready(_sim)
	assert_true(Singularity.discovered(_sim.state))
	var preview: Dictionary = Singularity.preview(_sim, NOW)
	assert_eq(preview["gain"], 2)
	assert_eq(preview["kf_after"], 3)
	assert_eq(preview["zd_earned"], 150)
	assert_eq(preview["needed"], 100)
	assert_eq(preview["next"], 225)
	assert_eq(preview["bonus_pct_after"], 30)


func test_backfill_counts_zero_days_already_earned() -> void:
	var state := GameState.new()
	state.zd_earned_cycle = -1
	state.zero_days = 7
	state.exploits["x_root"] = true
	state.exploits["x_child"] = true
	Singularity.backfill_cycle(state, _sim.content)
	assert_eq(state.zd_earned_cycle, 10, "7 unspent + 1 + 2 spent")
	state.zero_days = 99
	Singularity.backfill_cycle(state, _sim.content)
	assert_eq(state.zd_earned_cycle, 10, "only once")


func test_conditions() -> void:
	var state: GameState = _sim.state
	var one: Dictionary = {"type": "singularities", "min": 1}
	var two_modules: Dictionary = {"type": "kernel_owned", "min": 2}
	assert_false(Conditions.evaluate(one, state))
	state.singularities = 1
	state.kernel_modules["k_root"] = true
	assert_true(Conditions.evaluate(one, state))
	assert_almost_eq(Conditions.progress(two_modules, state), 0.5, 1e-9)
	assert_true(Conditions.evaluate({"type": "exploit_owned", "id": "k_root"}, state))
