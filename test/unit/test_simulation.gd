extends GutTest

var _state: GameState
var _sim: Simulation


func before_each() -> void:
	_state = GameState.new()
	_sim = Simulation.new(TestContent.db(), _state)


func _own(rig_id: String, count: int) -> void:
	_state.generators[rig_id] = count
	_sim.mark_dirty()


func _grant(upgrade_id: String) -> void:
	_state.upgrades[upgrade_id] = true
	_sim.mark_dirty()


func test_empty_state_produces_nothing() -> void:
	assert_true(_sim.rate().is_zero())
	assert_almost_eq(_sim.tap_value().to_float(), 1.0, 1e-12)


func test_production_golden_values() -> void:
	# alpha: 3 owned * 1/s * milestone x2 (>= 2 owned) = 6; beta: 1 * 10/s = 10.
	_own("alpha", 3)
	_own("beta", 1)
	assert_almost_eq(_sim.generator_production("alpha").to_float(), 6.0, 1e-9)
	assert_almost_eq(_sim.base_rate().to_float(), 16.0, 1e-9)
	# gen_mult x2 on alpha -> 12; base 22. Pool 1 + 0.1 + 5 ZD * 1% = 1.15; global x1.5.
	_grant("alpha_x2")
	_grant("pool_10")
	_grant("global_x15")
	_state.zero_days = 5
	_sim.mark_dirty()
	assert_almost_eq(_sim.base_rate().to_float(), 22.0, 1e-9)
	assert_almost_eq(_sim.rate().to_float(), 22.0 * 1.15 * 1.5, 1e-9)


func test_tap_golden_values() -> void:
	_own("alpha", 3)
	_own("beta", 1)
	_grant("tap_plus2")
	_grant("tap_x3")
	_grant("tap_rate10")
	# ((1 + 2) * 3 + 10% * base 16) = 10.6
	assert_almost_eq(_sim.tap_value().to_float(), 10.6, 1e-9)


func test_synergy() -> void:
	_own("alpha", 5)
	_own("beta", 1)
	_grant("synergy_ab")
	# beta: 10 * (1 + 10% * 5 alpha) = 15
	assert_almost_eq(_sim.generator_production("beta").to_float(), 15.0, 1e-9)


func test_milestone_doubles_output() -> void:
	_own("alpha", 1)
	var before: float = _sim.generator_production("alpha").to_float()
	_own("alpha", 2)
	assert_almost_eq(_sim.generator_production("alpha").to_float(), before * 2.0 * 2.0, 1e-9)


func test_tick_adds_rate_times_dt() -> void:
	_own("alpha", 1)
	_sim.tick(10.0)
	assert_almost_eq(_state.hashes.to_float(), 10.0, 1e-9)
	assert_almost_eq(_state.run_hashes.to_float(), 10.0, 1e-9)
	assert_almost_eq(_state.lifetime_hashes.to_float(), 10.0, 1e-9)
	assert_almost_eq(_state.playtime_s, 10.0, 1e-9)


func test_tick_in_small_steps_matches_one_big_step() -> void:
	_own("alpha", 3)
	for i: int in 100:
		_sim.tick(0.1)
	assert_almost_eq(_state.hashes.to_float(), 60.0, 1e-6)


func test_tap_adds_hashes_and_counts() -> void:
	var gained: BigNum = _sim.tap()
	assert_almost_eq(gained.to_float(), 1.0, 1e-12)
	assert_almost_eq(_state.hashes.to_float(), 1.0, 1e-12)
	assert_eq(_state.taps_total, 1)
	assert_eq(_state.run_taps, 1)
	assert_almost_eq(_state.overclock_meter, 2.0, 1e-12)


func test_buy_generator() -> void:
	assert_false(_sim.buy_generator("alpha", 1), "cannot afford")
	_state.hashes = BigNum.from_float(25.0)
	assert_true(_sim.buy_generator("alpha", 1))
	assert_almost_eq(_state.hashes.to_float(), 15.0, 1e-9)
	assert_eq(_state.owned("alpha"), 1)
	assert_almost_eq(_sim.rate().to_float(), 1.0, 1e-9, "cache invalidated by purchase")
	assert_true(_sim.buy_generator("alpha", 1))
	assert_almost_eq(_state.hashes.to_float(), 0.0, 1e-9)
	assert_false(_sim.buy_generator("ghost", 1))
	assert_false(_sim.buy_generator("alpha", 0))


func test_bulk_buy_uses_cost_k() -> void:
	_state.hashes = BigNum.from_float(1000.0)
	var cost: float = _sim.generator_cost("alpha", 5).to_float()
	assert_true(_sim.buy_generator("alpha", 5))
	assert_almost_eq(_state.hashes.to_float(), 1000.0 - cost, 1e-6)
	assert_eq(_state.owned("alpha"), 5)


func test_cost_mult_effect_applies_to_cost() -> void:
	var full: float = _sim.generator_cost("beta", 1).to_float()
	_grant("cheap_beta")
	assert_almost_eq(_sim.generator_cost("beta", 1).to_float(), full * 0.5, 1e-9)


func test_quantity_for_mode() -> void:
	_state.hashes = BigNum.from_float(100.0)
	assert_eq(_sim.quantity_for_mode("alpha", 10), 10)
	var expected: int = Economy.max_affordable(_sim.content.generator("alpha"), 0, _state.hashes)
	assert_eq(_sim.quantity_for_mode("alpha", Economy.BUY_MAX), expected)


func test_reveal_at_half_cost() -> void:
	assert_false(_sim.is_generator_revealed("alpha"))
	_state.hashes = BigNum.from_float(4.9)
	_sim.tick(0.0001)
	assert_false(_sim.is_generator_revealed("alpha"))
	_state.hashes = BigNum.from_float(5.0)
	_sim.tick(0.0001)
	assert_true(_sim.is_generator_revealed("alpha"))
	assert_false(_sim.is_generator_revealed("beta"))
	_state.hashes = BigNum.from_float(50.0)
	_sim.tap()
	assert_true(_sim.is_generator_revealed("beta"))


func test_reveal_is_permanent() -> void:
	_state.hashes = BigNum.from_float(60.0)
	_sim.tick(0.0001)
	_state.hashes = BigNum.zero()
	_sim.tick(0.0001)
	assert_true(_sim.is_generator_revealed("beta"))


func test_upgrade_status_flow() -> void:
	assert_eq(_sim.upgrade_status("needs_beta_4"), Simulation.UpgradeStatus.HIDDEN)
	_own("beta", 2)
	assert_eq(_sim.upgrade_status("needs_beta_4"), Simulation.UpgradeStatus.TEASED)
	_own("beta", 4)
	assert_eq(_sim.upgrade_status("needs_beta_4"), Simulation.UpgradeStatus.AVAILABLE)
	assert_false(_sim.can_buy_upgrade("needs_beta_4"), "not affordable")
	_state.hashes = BigNum.from_float(5.0)
	assert_true(_sim.buy_upgrade("needs_beta_4"))
	assert_eq(_sim.upgrade_status("needs_beta_4"), Simulation.UpgradeStatus.OWNED)
	assert_true(_state.hashes.is_zero())
	assert_false(_sim.buy_upgrade("needs_beta_4"), "cannot buy twice")
	assert_eq(_sim.upgrade_status("ghost"), Simulation.UpgradeStatus.HIDDEN)


func test_upgrade_purchase_invalidates_cache() -> void:
	_own("alpha", 1)
	_state.hashes = BigNum.from_float(1000.0)
	assert_almost_eq(_sim.rate().to_float(), 1.0, 1e-9)
	assert_true(_sim.buy_upgrade("global_x15"))
	assert_almost_eq(_sim.rate().to_float(), 1.5, 1e-9)


func test_preview_does_not_touch_cache() -> void:
	_own("alpha", 1)
	var extra: Array[Dictionary] = [{"type": "global_mult", "factor": 4}]
	assert_almost_eq(_sim.preview_rate(extra).to_float(), 4.0, 1e-9)
	assert_almost_eq(_sim.preview_rate([], "alpha", 1).to_float(), 2.0 * 2.0, 1e-9)
	assert_almost_eq(_sim.rate().to_float(), 1.0, 1e-9)
	var tap_extra: Array[Dictionary] = [{"type": "tap_mult", "factor": 3}]
	assert_almost_eq(_sim.preview_tap_value(tap_extra).to_float(), 3.0, 1e-9)


func test_overclock_buff_multiplies_and_expires() -> void:
	_own("alpha", 1)
	for i: int in 50:
		_sim.tap()
	assert_true(_sim.activate_overclock())
	assert_almost_eq(_sim.rate().to_float(), 3.0, 1e-9)
	_sim.tick(19.9)
	assert_almost_eq(_sim.rate().to_float(), 3.0, 1e-9)
	_sim.tick(0.2)
	assert_almost_eq(_sim.rate().to_float(), 1.0, 1e-9, "buff expired")
	assert_true(_state.buffs.is_empty())


func test_tap_buff() -> void:
	_sim.add_buff(Buff.new("tap_frenzy", Buff.KIND_TAP, 20.0, 15.0))
	assert_almost_eq(_sim.tap_value().to_float(), 20.0, 1e-9)
	assert_almost_eq(_sim.rate().to_float(), 0.0, 1e-9)


func test_currency_costs() -> void:
	var credit_item: Dictionary = {
		"id": "credit_item",
		"category": "global",
		"name_key": "K_NAME",
		"desc_key": "K_DESC",
		"cost": {"currency": "credits", "amount": "3"},
		"requires": [],
		"effects": [{"type": "global_mult", "factor": 2}],
	}
	var balance: Dictionary = TestContent.BALANCE.duplicate(true)
	var db: ContentDB = ContentDB.from_data(TestContent.generators(), [credit_item], balance)
	var sim := Simulation.new(db, _state)
	_state.credits = 2
	assert_false(sim.buy_upgrade("credit_item"))
	_state.credits = 5
	assert_true(sim.buy_upgrade("credit_item"))
	assert_eq(_state.credits, 2)


func test_huge_numbers_do_not_overflow() -> void:
	_own("beta", 400)
	_grant("global_x15")
	_state.hashes = BigNum.from_string("1e400")
	_sim.tick(1.0)
	assert_true(_state.hashes.exponent >= 400)
	assert_true(_sim.generator_cost("beta", 1).exponent > 100)


func test_buy_generators_buys_what_the_hashes_allow() -> void:
	_state.hashes = BigNum.from_float(130.0)
	var order: Dictionary[String, int] = {"alpha": 3, "beta": 2, "missing": 1}
	var bought: Dictionary[String, int] = _sim.buy_generators(order)
	# alpha x3 costs 10 + 15 + 22.5; beta x2 would cost 300, x1 costs 100 > the 82.5 left.
	assert_eq(bought, {"alpha": 3} as Dictionary[String, int])
	assert_eq(_state.owned("alpha"), 3)
	assert_eq(_state.owned("beta"), 0)
	assert_almost_eq(_state.hashes.to_float(), 82.5, 1e-9)
	assert_almost_eq(_sim.base_rate().to_float(), 6.0, 1e-9, "3 x 1 H/s, x2 milestone at 2")


func test_buy_generators_steps_down_to_an_affordable_quantity() -> void:
	_state.hashes = BigNum.from_float(30.0)
	assert_eq(_sim.buy_generators({"alpha": 5}), {"alpha": 2} as Dictionary[String, int])
	assert_almost_eq(_state.hashes.to_float(), 5.0, 1e-9)
