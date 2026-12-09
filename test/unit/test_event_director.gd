extends GutTest

var _sim: Simulation
var _rng: RandomNumberGenerator
var _director: EventDirector


func before_each() -> void:
	_sim = Simulation.new(TestContent.meta_db(), GameState.new())
	_rng = RandomNumberGenerator.new()
	_rng.seed = 12345
	_director = EventDirector.new(_sim.content, _rng)


func _advance(seconds: float, can_spawn: bool = true) -> String:
	var result: String = EventDirector.NONE
	var elapsed: float = 0.0
	while elapsed < seconds - 1e-9:
		var outcome: String = _director.tick(_sim, 0.5, can_spawn)
		if outcome != EventDirector.NONE:
			result = outcome
		elapsed += 0.5
	return result


func test_first_event_after_first_delay() -> void:
	assert_eq(_advance(89.0), EventDirector.NONE)
	assert_false(_director.has_active())
	assert_eq(_advance(1.0), EventDirector.SPAWNED)
	assert_true(_director.has_active())
	assert_eq(_sim.state.events_seen, 1)
	var pos_x: float = float(_director.active["x"])
	assert_true(pos_x >= 0.0 and pos_x <= 1.0)


func test_countdown_pauses_while_blocked() -> void:
	_advance(200.0, false)
	assert_false(_director.has_active())
	assert_eq(_advance(90.0), EventDirector.SPAWNED)


func test_event_expires_after_lifetime_and_counts_a_miss() -> void:
	_advance(90.0)
	assert_eq(_advance(11.5), EventDirector.NONE)
	assert_eq(_advance(0.5), EventDirector.EXPIRED)
	assert_false(_director.has_active())
	assert_eq(_sim.state.flags[SecretBadges.FLAG_MISSED_STREAK], 1)
	var next: float = _sim.state.events_next_in_s
	assert_true(next >= 180.0 and next <= 420.0, "next interval in U(180, 420)")


func test_never_overlaps() -> void:
	_advance(90.0)
	for i: int in 23:
		assert_ne(_director.tick(_sim, 0.5, true), EventDirector.SPAWNED)
	assert_eq(_sim.state.events_seen, 1)


func test_catch_counts_and_resets_streak() -> void:
	_sim.state.flags[SecretBadges.FLAG_MISSED_STREAK] = 4
	assert_true(_director.catch_event(_sim).is_empty(), "nothing to catch")
	_advance(90.0)
	var report: Dictionary = _director.catch_event(_sim)
	assert_true(report.has("reward"))
	assert_eq(_sim.state.events_caught, 1)
	assert_eq(_sim.state.flags[SecretBadges.FLAG_MISSED_STREAK], 0)
	assert_false(_director.has_active())


func test_interval_effect_shortens_timers() -> void:
	_sim.state.zero_days = 1
	_sim.buy_exploit("x_events")
	assert_eq(_advance(44.5), EventDirector.NONE)
	assert_eq(_advance(0.5), EventDirector.SPAWNED)


func test_reward_distribution_roughly_matches_weights() -> void:
	var counts: Dictionary = {}
	for i: int in 4000:
		var reward: String = _director.pick_reward()
		counts[reward] = int(counts.get(reward, 0)) + 1
	assert_almost_eq(float(counts["lump_sum"]) / 4000.0, 0.45, 0.04)
	assert_almost_eq(float(counts["production_frenzy"]) / 4000.0, 0.30, 0.04)
	assert_almost_eq(float(counts["tap_frenzy"]) / 4000.0, 0.15, 0.03)
	assert_almost_eq(float(counts["free_rig"]) / 4000.0, 0.05, 0.02)
	assert_almost_eq(float(counts["data_cache"]) / 4000.0, 0.05, 0.02)


func test_lump_sum_between_60_and_300_seconds_of_idle_rate() -> void:
	_sim.state.generators["beta"] = 10
	_sim.mark_dirty()
	var rate: float = _sim.idle_rate().to_float()
	var report: Dictionary = _director.apply_reward(_sim, "lump_sum")
	var amount: float = (report["amount"] as BigNum).to_float()
	assert_true(amount >= rate * 60.0 - 1e-6 and amount <= rate * 300.0 + 1e-6)
	assert_almost_eq(_sim.state.hashes.to_float(), amount, 1e-6)


func test_lump_sum_has_a_tap_floor() -> void:
	var report: Dictionary = _director.apply_reward(_sim, "lump_sum")
	assert_almost_eq((report["amount"] as BigNum).to_float(), 20.0, 1e-9)


func test_frenzies_replace_instead_of_stacking() -> void:
	_sim.state.generators["alpha"] = 1
	_director.apply_reward(_sim, "production_frenzy")
	_director.apply_reward(_sim, "production_frenzy")
	assert_eq(_sim.state.buffs.size(), 1)
	assert_almost_eq(_sim.rate().to_float(), 7.0, 1e-9)
	_director.apply_reward(_sim, "tap_frenzy")
	assert_almost_eq(_sim.tap_value().to_float(), 20.0, 1e-9)


func test_free_rig_needs_an_owned_tier_2_rig() -> void:
	_sim.state.generators["alpha"] = 3
	var report: Dictionary = _director.apply_reward(_sim, "free_rig")
	assert_eq(report["reward"], "lump_sum", "falls back")
	_sim.state.generators["beta"] = 2
	report = _director.apply_reward(_sim, "free_rig")
	assert_eq(report["rig_id"], "beta")
	assert_eq(_sim.state.owned("beta"), 3)
	assert_true(bool(_sim.state.flags[SecretBadges.FLAG_JACKPOT]))


func test_data_cache_needs_operations_unlock() -> void:
	assert_eq(_director.apply_reward(_sim, "data_cache")["reward"], "lump_sum")
	_sim.state.lifetime_hashes = BigNum.from_float(1e6)
	var report: Dictionary = _director.apply_reward(_sim, "data_cache")
	var credits: int = report["credits"]
	assert_true(credits >= 1 and credits <= 3)
	assert_eq(_sim.state.credits, credits)


func test_same_seed_same_sequence() -> void:
	var other_rng := RandomNumberGenerator.new()
	other_rng.seed = 12345
	var other := EventDirector.new(_sim.content, other_rng)
	for i: int in 50:
		assert_eq(_director.pick_reward(), other.pick_reward())
