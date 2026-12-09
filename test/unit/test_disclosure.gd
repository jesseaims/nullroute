extends GutTest

var _state: GameState
var _balance: Balance


func before_each() -> void:
	_state = GameState.new()
	_balance = TestContent.db().balance


func test_only_terminal_at_start() -> void:
	assert_eq(Disclosure.unlocked_tabs(_state), PackedStringArray(["terminal"]))
	assert_true(Disclosure.update(_state, _balance).is_empty())


func test_rigs_unlock_at_lifetime_threshold() -> void:
	_state.lifetime_hashes = BigNum.from_float(14.0)
	assert_true(Disclosure.update(_state, _balance).is_empty())
	_state.lifetime_hashes = BigNum.from_float(15.0)
	assert_eq(Disclosure.update(_state, _balance), PackedStringArray(["rigs"]))
	assert_true(Disclosure.is_unlocked(_state, "rigs"))
	assert_true(Disclosure.update(_state, _balance).is_empty(), "only once")


func test_upgrades_unlock_after_first_rig_and_order_is_stable() -> void:
	_state.generators["alpha"] = 1
	assert_eq(Disclosure.update(_state, _balance), PackedStringArray(["upgrades"]))
	_state.lifetime_hashes = BigNum.from_float(100.0)
	Disclosure.update(_state, _balance)
	assert_eq(Disclosure.unlocked_tabs(_state), PackedStringArray(["terminal", "rigs", "upgrades"]))


func test_unlocks_survive_a_save_round_trip() -> void:
	_state.lifetime_hashes = BigNum.from_float(20.0)
	Disclosure.update(_state, _balance)
	Disclosure.mark_hint(_state, "hold")
	Disclosure.mark_boot_done(_state)
	var text: String = SaveCodec.to_text(SaveCodec.encode(_state, "0.1.0", 1))
	var loaded: GameState = SaveCodec.decode_text(text)["state"]
	assert_true(Disclosure.is_unlocked(loaded, "rigs"))
	assert_true(Disclosure.hint_seen(loaded, "hold"))
	assert_false(Disclosure.hint_seen(loaded, "other"))
	assert_true(Disclosure.boot_done(loaded))


func test_hints_are_recorded_once() -> void:
	Disclosure.mark_hint(_state, "hold")
	Disclosure.mark_hint(_state, "hold")
	assert_eq((_state.flags[Disclosure.FLAG_HINTS] as Array).size(), 1)
