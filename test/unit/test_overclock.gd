extends GutTest

var _state: GameState
var _balance: Balance


func before_each() -> void:
	_state = GameState.new()
	_balance = TestContent.db().balance


func _fill() -> void:
	for i: int in 50:
		Overclock.on_tap(_state, _balance)


func test_tap_fills_meter_up_to_max() -> void:
	Overclock.on_tap(_state, _balance)
	assert_almost_eq(_state.overclock_meter, 2.0, 1e-12)
	for i: int in 100:
		Overclock.on_tap(_state, _balance)
	assert_almost_eq(_state.overclock_meter, 100.0, 1e-12)


func test_decay_starts_after_delay() -> void:
	_fill()
	Overclock.tick(_state, _balance, 1.5)
	assert_almost_eq(_state.overclock_meter, 100.0, 1e-12, "no decay within 2 s")
	Overclock.tick(_state, _balance, 1.0)
	assert_almost_eq(_state.overclock_meter, 95.0, 1e-9)
	Overclock.tick(_state, _balance, 100.0)
	assert_almost_eq(_state.overclock_meter, 0.0, 1e-12)


func test_tap_resets_decay_timer() -> void:
	_fill()
	Overclock.tick(_state, _balance, 1.9)
	Overclock.on_tap(_state, _balance)
	Overclock.tick(_state, _balance, 1.9)
	assert_almost_eq(_state.overclock_meter, 100.0, 1e-12)


func test_activation_rules() -> void:
	assert_false(Overclock.can_activate(_state, _balance))
	_fill()
	assert_true(Overclock.can_activate(_state, _balance))
	assert_true(Overclock.activate(_state, _balance, EffectTotals.new()))
	assert_true(Overclock.is_active(_state))
	assert_almost_eq(_state.buff_remaining(Overclock.BUFF_ID), 20.0, 1e-12)
	assert_almost_eq(_state.buffs[0].factor, 3.0, 1e-12)
	assert_almost_eq(_state.overclock_meter, 0.0, 1e-12)
	assert_almost_eq(_state.overclock_cooldown_s, 140.0, 1e-12)
	assert_false(Overclock.activate(_state, _balance, EffectTotals.new()))


func test_meter_does_not_fill_while_active() -> void:
	_fill()
	Overclock.activate(_state, _balance, EffectTotals.new())
	Overclock.on_tap(_state, _balance)
	assert_almost_eq(_state.overclock_meter, 0.0, 1e-12)


func test_cooldown_blocks_reactivation() -> void:
	_fill()
	Overclock.activate(_state, _balance, EffectTotals.new())
	_state.buffs.clear()
	_fill()
	assert_false(Overclock.can_activate(_state, _balance))
	Overclock.tick(_state, _balance, 140.0)
	_fill()
	assert_true(Overclock.can_activate(_state, _balance))


func test_effects_modify_power_duration_cooldown() -> void:
	var totals := EffectTotals.new()
	totals.overclock_power = 1.0
	totals.overclock_duration = 10.0
	totals.overclock_cooldown_mult = 0.5
	_fill()
	Overclock.activate(_state, _balance, totals)
	assert_almost_eq(_state.buffs[0].factor, 4.0, 1e-12)
	assert_almost_eq(_state.buffs[0].remaining_s, 30.0, 1e-12)
	assert_almost_eq(_state.overclock_cooldown_s, 90.0, 1e-12)
