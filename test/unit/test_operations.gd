extends GutTest

const NOW: int = 1765300000

var _sim: Simulation
var _rng: RandomNumberGenerator


func before_each() -> void:
	_sim = Simulation.new(TestContent.economy_db(), GameState.new())
	_rng = RandomNumberGenerator.new()
	_rng.seed = 42
	assert_true(_sim.content.is_valid(), str(_sim.content.errors))
	_sim.state.lifetime_hashes = BigNum.from_float(1e6)
	_sim.state.hashes = BigNum.from_float(1e6)


func _beta(count: int) -> void:
	_sim.state.generators["beta"] = count
	_sim.mark_dirty()


func test_unlock_follows_lifetime_hashes() -> void:
	_sim.state.lifetime_hashes = BigNum.from_float(999999)
	assert_false(Operations.is_unlocked(_sim.state, _sim.content))
	assert_eq(Operations.start_error(_sim, "alpha_corp", 0), Operations.ERR_LOCKED)
	_sim.state.lifetime_hashes = BigNum.from_float(1e6)
	assert_true(Operations.is_unlocked(_sim.state, _sim.content))
	assert_eq(Operations.start_error(_sim, "beta_corp", 0), Operations.ERR_LOCKED)
	assert_eq(Operations.start_error(_sim, "alpha_corp", 0), Operations.OK)


func test_cost_scales_with_idle_rate_and_has_a_floor() -> void:
	assert_true(Operations.cost(_sim, "alpha_corp", 0).approx_eq(BigNum.from_float(10)))
	_beta(1)
	assert_true(Operations.cost(_sim, "alpha_corp", 0).approx_eq(BigNum.from_float(100)))
	assert_true(Operations.cost(_sim, "alpha_corp", 1).approx_eq(BigNum.from_float(200)))
	assert_true(Operations.cost(_sim, "nope", 0).is_zero())
	assert_true(Operations.cost(_sim, "alpha_corp", 9).is_zero())


func test_start_pays_and_records_wall_clock_times() -> void:
	_beta(1)
	assert_true(Operations.start(_sim, "alpha_corp", 1, NOW))
	assert_true(_sim.state.hashes.approx_eq(BigNum.from_float(1e6 - 200)))
	assert_eq(_sim.state.operations.size(), 1)
	var slot: Dictionary = _sim.state.operations[0]
	assert_eq(slot["target"], "alpha_corp")
	assert_eq(slot["tier"], 1)
	assert_eq(slot["started_at_unix"], NOW)
	assert_eq(slot["ends_at_unix"], NOW + 200)


func test_slots_limit_starts() -> void:
	assert_eq(Operations.slot_count(_sim), 1)
	assert_true(Operations.start(_sim, "alpha_corp", 0, NOW))
	assert_eq(Operations.start_error(_sim, "alpha_corp", 0), Operations.ERR_NO_SLOT)
	assert_false(Operations.start(_sim, "alpha_corp", 0, NOW))
	_sim.state.market_items["slot_1"] = 1
	_sim.mark_dirty()
	assert_eq(Operations.slot_count(_sim), 2)
	assert_true(Operations.start(_sim, "alpha_corp", 0, NOW))


func test_slot_count_adds_market_slots_and_is_clamped() -> void:
	_sim.state.market_items["slot_1"] = 1
	_sim.state.market_items["slot_2"] = 1
	_sim.mark_dirty()
	assert_eq(Operations.slot_count(_sim), 3)
	_sim.totals().op_slots = 10
	assert_eq(Operations.slot_count(_sim), 4)


func test_cannot_start_without_hashes() -> void:
	_sim.state.hashes = BigNum.from_float(5)
	assert_eq(Operations.start_error(_sim, "alpha_corp", 0), Operations.ERR_TOO_EXPENSIVE)
	assert_false(Operations.start(_sim, "alpha_corp", 0, NOW))
	assert_true(_sim.state.hashes.approx_eq(BigNum.from_float(5)))
	assert_eq(_sim.state.operations.size(), 0)


func test_remaining_and_progress() -> void:
	Operations.start(_sim, "alpha_corp", 0, NOW)
	var slot: Dictionary = _sim.state.operations[0]
	assert_eq(Operations.remaining_s(slot, NOW), 100)
	assert_eq(Operations.remaining_s(slot, NOW + 25), 75)
	assert_almost_eq(Operations.progress(slot, NOW + 25), 0.25, 1e-6)
	assert_false(Operations.is_finished(slot, NOW + 99))
	assert_true(Operations.is_finished(slot, NOW + 100))
	assert_eq(Operations.remaining_s(slot, NOW + 500), 0)
	assert_almost_eq(Operations.progress(slot, NOW + 500), 1.0, 1e-6)


func test_clock_set_backwards_never_finishes_or_overflows() -> void:
	Operations.start(_sim, "alpha_corp", 0, NOW)
	var slot: Dictionary = _sim.state.operations[0]
	assert_false(Operations.is_finished(slot, NOW - 3600))
	assert_eq(Operations.remaining_s(slot, NOW - 3600), 100)
	assert_almost_eq(Operations.progress(slot, NOW - 3600), 0.0, 1e-6)


func test_collect_only_when_finished() -> void:
	Operations.start(_sim, "alpha_corp", 2, NOW)
	assert_eq(Operations.collect(_sim, 0, NOW + 10, _rng), {})
	assert_eq(Operations.collect(_sim, 3, NOW + 10, _rng), {})
	var result: Dictionary = Operations.collect(_sim, 0, NOW + 300, _rng)
	assert_eq(result["credits"], 15)
	assert_eq(_sim.state.credits, 15)
	assert_eq(_sim.state.operations_done, 1)
	assert_eq(_sim.state.operations.size(), 0)


func test_reward_uses_op_reward_mult() -> void:
	var content: ContentDB = _sim.content
	assert_eq(Operations.reward(_sim, "alpha_corp", 0), 5)
	var boosted: Simulation = Simulation.new(content, GameState.new())
	boosted.totals().op_reward_mult = 1.5
	assert_eq(Operations.reward(boosted, "alpha_corp", 1), 15)


func test_loot_fragments_unlock_themes_in_order() -> void:
	var fragments: int = 0
	var unlocked: Array[String] = []
	for i: int in 40:
		_sim.state.hashes = BigNum.from_float(1e6)
		Operations.start(_sim, "alpha_corp", 0, NOW)
		var result: Dictionary = Operations.collect(_sim, 0, NOW + 100, _rng)
		if result["fragment"]:
			fragments += 1
		if not str(result["theme"]).is_empty():
			unlocked.append(str(result["theme"]))
	assert_eq(unlocked, ["amber", "ice"] as Array[String], "two themes, two fragments each")
	assert_eq(fragments, 4, "no more fragments once every theme is owned")
	assert_eq(_sim.state.theme_fragments, 0)


func test_take_newly_finished_announces_once() -> void:
	_sim.state.market_items["slot_1"] = 1
	_sim.mark_dirty()
	Operations.start(_sim, "alpha_corp", 0, NOW)
	Operations.start(_sim, "alpha_corp", 1, NOW)
	assert_eq(Operations.take_newly_finished(_sim.state, NOW + 50), [] as Array[int])
	assert_eq(Operations.take_newly_finished(_sim.state, NOW + 150), [0] as Array[int])
	assert_eq(Operations.take_newly_finished(_sim.state, NOW + 150), [] as Array[int])
	assert_eq(Operations.take_newly_finished(_sim.state, NOW + 9999), [1] as Array[int])


func test_finished_between_counts_offline_completions() -> void:
	_sim.state.market_items["slot_1"] = 1
	_sim.mark_dirty()
	Operations.start(_sim, "alpha_corp", 0, NOW)
	Operations.start(_sim, "alpha_corp", 3, NOW)
	assert_eq(Operations.finished_between(_sim.state, NOW, NOW + 50), 0)
	assert_eq(Operations.finished_between(_sim.state, NOW + 50, NOW + 150), 1)
	assert_eq(Operations.finished_between(_sim.state, NOW + 50, NOW + 400), 2)
	assert_eq(Operations.finished_between(_sim.state, NOW + 100, NOW + 400), 1)
	assert_eq(Operations.finished_count(_sim.state, NOW + 150), 1)
	assert_eq(Operations.finished_count(_sim.state, NOW + 400), 2)


func test_prestige_drops_running_and_keeps_finished() -> void:
	_sim.state.market_items["slot_1"] = 1
	_sim.mark_dirty()
	Operations.start(_sim, "alpha_corp", 0, NOW)
	Operations.start(_sim, "alpha_corp", 3, NOW)
	Operations.on_prestige(_sim.state, NOW + 150)
	assert_eq(_sim.state.operations.size(), 1)
	assert_eq(_sim.state.operations[0]["tier"], 0)


func test_prestige_perform_cancels_running_operations() -> void:
	Operations.start(_sim, "alpha_corp", 3, NOW)
	_sim.state.run_hashes = BigNum.from_float(1e12)
	assert_eq(Prestige.preview(_sim, NOW + 1)["ops_lost"], 1)
	assert_eq(Prestige.perform(_sim, NOW + 1), 1)
	assert_eq(_sim.state.operations.size(), 0)


func test_operations_survive_a_save_round_trip() -> void:
	Operations.start(_sim, "alpha_corp", 1, NOW)
	_sim.state.operations[0]["announced"] = true
	var restored: GameState = SaveCodec.state_from_dict(SaveCodec.state_to_dict(_sim.state))
	assert_eq(restored.operations.size(), 1)
	assert_eq(restored.operations[0], _sim.state.operations[0])
	var later: Simulation = Simulation.new(_sim.content, restored)
	var result: Dictionary = Operations.collect(later, 0, NOW + 8 * 3600, _rng)
	assert_eq(result["credits"], 10, "finished while the app was closed")
