extends GutTest
## The main scene on a fresh game: boot, tapping, tab unlocks, first purchase.

const MAIN_SCENE: String = "res://src/ui/main.tscn"

var _old_state: GameState
var _main: Control


func before_each() -> void:
	_old_state = GameService.state
	GameService.replace_state(GameState.new())
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	add_child_autofree(_main)


func after_each() -> void:
	GameService.replace_state(_old_state)


func _tap(times: int) -> void:
	var execute: Button = _main.get_node("%TerminalScreen").get_node("%ExecuteButton")
	for i: int in times:
		execute.button_down.emit()
		execute.button_up.emit()


func _nav_buttons() -> int:
	return (_main.get_node("%NavBar") as Node).get_child_count()


func test_boot_plays_once_then_is_skippable() -> void:
	var boot: Control = _main.get_node("%BootSequence")
	assert_true(boot.visible)
	boot.call("finish")
	assert_false(boot.visible)
	assert_true(Disclosure.boot_done(GameService.state))


func test_taps_unlock_rigs_and_first_rig_unlocks_upgrades() -> void:
	assert_eq(_nav_buttons(), 1, "only the Terminal at start")
	_tap(15)
	assert_eq(GameService.state.taps_total, 15)
	GameService.check_discoveries()
	assert_eq(_nav_buttons(), 2, "Rigs unlocked at 15 hashes")
	var rigs: Node = _main.get_node("%RigsScreen")
	var row: Node = rigs.get_node("%RigList").get_child(0)
	row.emit_signal("buy_pressed", "burner_laptop")
	assert_eq(GameService.state.owned("burner_laptop"), 1)
	GameService.check_discoveries()
	assert_eq(_nav_buttons(), 3, "Upgrades unlocked after the first rig")


func test_console_logs_purchases() -> void:
	GameService.state.hashes = BigNum.from_float(100.0)
	var before: int = GameService.console.last_serial()
	GameService.buy_generator("burner_laptop", 1)
	assert_gt(GameService.console.last_serial(), before)
	var last: Dictionary = GameService.console.entries().back()
	assert_eq(last["key"], "LOG_BOUGHT_RIG")
