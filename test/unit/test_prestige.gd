extends GutTest

const NOW: int = 1765300000

var _sim: Simulation


func before_each() -> void:
	_sim = Simulation.new(TestContent.meta_db(), GameState.new())
	SecretBadges.register(_sim)


func _gain(run: float) -> int:
	return Prestige.zd_gain(BigNum.from_float(run), _sim.content.balance)


func test_gain_formula() -> void:
	assert_eq(_gain(0.0), 0)
	assert_eq(_gain(9.99e11), 0)
	assert_eq(_gain(1e12), 1)
	assert_eq(_gain(4e12), 2)
	assert_eq(_gain(8.99e12), 2)
	assert_eq(_gain(9e12), 3, "exact squares do not lose a point to rounding")
	assert_eq(_gain(1e14), 10)
	assert_eq(_gain(1e20), 10000)


func test_gain_is_monotonic() -> void:
	var previous: int = 0
	var run: float = 1e10
	while run < 1e30:
		var gain: int = _gain(run)
		assert_true(gain >= previous, "monotonic at " + str(run))
		previous = gain
		run *= 1.37


func test_next_threshold() -> void:
	_sim.state.run_hashes = BigNum.from_float(5e12)
	assert_true(Prestige.next_threshold(_sim).approx_eq(BigNum.from_float(9e12), 1e-9))


func test_preview_counts_unspent_zero_days() -> void:
	_sim.state.zero_days = 10
	_sim.state.run_hashes = BigNum.from_float(1e14)
	var preview: Dictionary = Prestige.preview(_sim)
	assert_eq(preview["gain"], 10)
	assert_eq(preview["zero_days_after"], 20)
	assert_almost_eq(float(preview["pool_now"]), 1.1, 1e-9)
	assert_almost_eq(float(preview["pool_after"]), 1.2, 1e-9)
	assert_almost_eq(float(preview["mult_change"]), 1.2 / 1.1, 1e-9)


func test_unavailable_changes_nothing() -> void:
	_sim.state.run_hashes = BigNum.from_float(1e11)
	_sim.state.generators["alpha"] = 5
	assert_false(Prestige.can_prestige(_sim))
	assert_eq(Prestige.perform(_sim, NOW), 0)
	assert_eq(_sim.state.owned("alpha"), 5)


func test_resets_run_and_keeps_meta() -> void:
	var state: GameState = _sim.state
	state.run_hashes = BigNum.from_float(4e12)
	state.hashes = BigNum.from_float(3e12)
	state.lifetime_hashes = BigNum.from_float(5e12)
	state.generators["alpha"] = 40
	state.revealed_generators["beta"] = true
	state.upgrades["tap_plus2"] = true
	state.buffs.append(Buff.new("overclock", Buff.KIND_PRODUCTION, 3.0, 10.0))
	state.overclock_meter = 50.0
	state.overclock_cooldown_s = 30.0
	state.events_next_in_s = 12.0
	state.run_taps = 99
	state.credits = 7
	state.zero_days = 3
	state.exploits["x_root"] = true
	state.achievements["alpha_1"] = true
	state.taps_total = 500
	state.flags["boot_done"] = true
	assert_eq(Prestige.perform(_sim, NOW), 2)
	assert_true(state.hashes.is_zero())
	assert_true(state.run_hashes.is_zero())
	assert_eq(state.run_taps, 0)
	assert_eq(state.run_started_at_unix, NOW)
	assert_true(state.generators.is_empty())
	assert_true(state.upgrades.is_empty())
	assert_true(state.buffs.is_empty())
	assert_eq(state.overclock_meter, 0.0)
	assert_eq(state.overclock_cooldown_s, 0.0)
	assert_eq(state.events_next_in_s, -1.0)
	assert_false(state.revealed_generators.has("beta"))
	assert_eq(state.credits, 7)
	assert_eq(state.zero_days, 5)
	assert_true(state.exploits.has("x_root"))
	assert_true(state.achievements.has("alpha_1"))
	assert_eq(state.taps_total, 500)
	assert_true(state.lifetime_hashes.approx_eq(BigNum.from_float(5e12)))
	assert_eq(state.prestiges, 1)
	assert_eq(state.prestige_layers[0]["count"], 1)
	assert_true(bool(state.flags["boot_done"]))
	assert_true(_sim.rate().is_zero(), "cache refreshed after reset")


func test_unspent_zero_days_raise_production() -> void:
	_sim.state.generators["alpha"] = 1
	_sim.mark_dirty()
	var base: float = _sim.rate().to_float()
	_sim.state.zero_days = 25
	_sim.mark_dirty()
	assert_almost_eq(_sim.rate().to_float(), base * 1.25, 1e-9)


func test_panic_button_within_window() -> void:
	_sim.state.playtime_s = 1000.0
	_sim.state.run_hashes = BigNum.from_float(1e12)
	Prestige.update_ready(_sim)
	assert_true(bool(_sim.state.flags[Prestige.FLAG_EVER_READY]))
	_sim.state.playtime_s = 1100.0
	Prestige.perform(_sim, NOW)
	assert_true(bool(_sim.state.flags.get(SecretBadges.FLAG_PANIC_BUTTON, false)))
	assert_false(_sim.state.flags.has(Prestige.FLAG_READY_AT), "cleared for the next run")


func test_no_panic_button_after_window() -> void:
	_sim.state.playtime_s = 1000.0
	_sim.state.run_hashes = BigNum.from_float(1e12)
	Prestige.update_ready(_sim)
	_sim.state.playtime_s = 1121.0
	Prestige.perform(_sim, NOW)
	assert_false(bool(_sim.state.flags.get(SecretBadges.FLAG_PANIC_BUTTON, false)))


func test_prestige_survives_save_round_trip() -> void:
	_sim.state.run_hashes = BigNum.from_float(1e14)
	Prestige.perform(_sim, NOW)
	_sim.buy_exploit("x_root")
	var text: String = SaveCodec.to_text(SaveCodec.encode(_sim.state, "0.1.0", NOW))
	var loaded: GameState = SaveCodec.decode_text(text)["state"]
	assert_eq(loaded.zero_days, 9)
	assert_eq(loaded.prestiges, 1)
	assert_true(loaded.exploits.has("x_root"))
	assert_eq(int(loaded.prestige_layers[0]["count"]), 1)
