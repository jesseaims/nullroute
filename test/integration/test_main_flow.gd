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
	assert_eq(_nav_buttons(), 4, "Upgrades and More (first badge) unlocked after the first rig")


func test_console_logs_purchases() -> void:
	GameService.state.hashes = BigNum.from_float(100.0)
	var before: int = GameService.console.last_serial()
	GameService.buy_generator("burner_laptop", 1)
	assert_gt(GameService.console.last_serial(), before)
	var last: Dictionary = GameService.console.entries().back()
	assert_eq(last["key"], "LOG_BOUGHT_RIG")


func test_prestige_from_the_exploits_screen() -> void:
	GameService.debug_add_hashes(BigNum.from_float(1e12))
	GameService.check_discoveries()
	var screen: Node = _main.get_node("%ExploitsScreen")
	screen.call("refresh")
	var button: HoldButton = screen.get_node("%PrestigeButton")
	assert_false(button.disabled)
	button.confirmed.emit()
	assert_eq(GameService.state.prestiges, 1)
	assert_eq(GameService.state.zero_days, 1)


func test_kernel_view_appears_and_triggers_the_singularity() -> void:
	var screen: ExploitsScreen = _main.get_node("%ExploitsScreen")
	screen.refresh()
	var chips: HBoxContainer = screen.get_child(0)
	assert_false(chips.visible, "no KERNEL chip before the first Singularity is available")
	screen.show_layer(ContentDB.LAYER_KERNEL)
	assert_eq(screen.current_layer(), ContentDB.LAYER_ZERO_DAY, "kernel view stays hidden")
	GameService.state.zd_earned_cycle = 300
	GameService.check_discoveries()
	screen.refresh()
	assert_true(chips.visible)
	screen.show_layer(ContentDB.LAYER_KERNEL)
	var button: HoldButton = screen.get_node("%PrestigeButton")
	assert_false(button.disabled)
	assert_almost_eq(button.hold_time_s, ExploitsScreen.SINGULARITY_HOLD_S, 1e-9)
	button.confirmed.emit()
	assert_eq(GameService.state.singularities, 1)
	assert_eq(GameService.state.kernel_fragments, 3)
	assert_eq(screen.current_layer(), ContentDB.LAYER_KERNEL)


func test_more_screen_panes_refresh() -> void:
	var more: Node = _main.get_node("%MoreScreen")
	for pane: String in ["stats", "badges", "market", "settings", "diagnostics"]:
		more.call("show_pane", pane)
	assert_true(true, "every pane refreshed without errors")


func test_ops_screen_starts_and_collects_an_operation() -> void:
	var state: GameState = GameService.state
	state.lifetime_hashes = BigNum.from_float(1e7)
	state.hashes = BigNum.from_float(1e7)
	GameService.check_discoveries()
	assert_true(Disclosure.is_unlocked(state, Disclosure.TAB_OPS))
	_main.call("_show_tab", Disclosure.TAB_OPS)
	var ops: Node = _main.get_node("%OpsScreen")
	ops.call("refresh")
	var start: TapRow = ops.get("_start_row")
	start.tapped.emit()
	assert_eq(state.operations.size(), 1)
	state.operations[0]["ends_at_unix"] = GameService.now_unix() - 1
	ops.call("refresh")
	var views: Array[Dictionary] = ops.get("_slot_views")
	var collect: TapRow = views[0]["collect"]
	assert_true(collect.visible)
	collect.tapped.emit()
	assert_eq(state.operations.size(), 0)
	assert_gt(state.credits, 0)
	var hints: int = 0
	for entry: Dictionary in GameService.console.entries():
		if entry["key"] == "LOG_HINT_MARKET":
			hints += 1
	assert_eq(hints, 1, "the first collect explains where Credits go")
	ops.emit_signal("market_requested")
	assert_true(_main.get_node("%MoreScreen").visible, "OPEN BLACK MARKET leads to MORE")
	assert_eq(_main.get_node("%MoreScreen").get("_current"), "market")
	_main.get_node("%TopBar").emit_signal("currencies_tapped")
	assert_eq(_main.get_node("%MoreScreen").get("_current"), "market")
	# Leave OPS so after_each's state swap does not rebuild it while the scene is freed.
	_main.call("_show_tab", Disclosure.TAB_TERMINAL)
	await get_tree().process_frame


func test_market_buys_and_equips_a_theme() -> void:
	var state: GameState = GameService.state
	state.lifetime_hashes = BigNum.from_float(1e7)
	state.credits = 1000
	GameService.check_discoveries()
	var more: Node = _main.get_node("%MoreScreen")
	_main.call("_show_tab", Disclosure.TAB_MORE)
	more.call("show_pane", "market")
	var pane: Node = more.get("_panes")["market"]
	var cards: Dictionary = pane.get("_cards")
	(cards["amber_crt"]["action"] as TapRow).tapped.emit()
	assert_true(BlackMarket.owns_theme(state, "amber_crt"))
	assert_eq(state.active_theme, "amber_crt", "a bought theme is equipped at once")
	var amber: Dictionary = GameService.content.themes["amber_crt"]["colors"]
	assert_eq(ThemeBuilder.current_colors["background"], amber["background"])
	(cards["phosphor"]["action"] as TapRow).tapped.emit()
	assert_eq(BlackMarket.active_theme(state, GameService.content), "phosphor")
	(cards["paper"]["try"] as TapRow).tapped.emit()
	var paper: Dictionary = GameService.content.themes["paper"]["colors"]
	assert_eq(ThemeBuilder.current_colors["background"], paper["background"], "try previews")
	assert_false(BlackMarket.owns_theme(state, "paper"))
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var phosphor: Dictionary = GameService.content.themes["phosphor"]["colors"]
	assert_eq(
		ThemeBuilder.current_colors["background"],
		phosphor["background"],
		"leaving the app ends the preview"
	)


func test_batch_mode_exploit_sets_max_buy_mode() -> void:
	var rigs: Node = _main.get_node("%RigsScreen")
	assert_eq(rigs.get("_mode"), 1)
	GameService.state.zero_days = 10
	for exploit_id: String in ["ps_01", "ps_09"]:
		assert_true(GameService.buy_exploit(exploit_id))
	assert_eq(rigs.get("_mode"), Economy.BUY_MAX)


func test_more_panes_let_drags_reach_the_scroll_container() -> void:
	var more: Node = _main.get_node("%MoreScreen")
	for pane: String in ["stats", "badges", "market", "settings", "diagnostics"]:
		more.call("show_pane", pane)
	await get_tree().process_frame
	var blocking: PackedStringArray = []
	_collect_blocking(more.get_node("%PaneHost"), blocking)
	assert_eq(blocking, PackedStringArray(), "controls that would swallow scroll drags")


func _collect_blocking(node: Node, found: PackedStringArray) -> void:
	var control: Control = node as Control
	if control != null and control.mouse_filter == Control.MOUSE_FILTER_STOP:
		found.append("%s (%s)" % [control.name, control.get_class()])
	for child: Node in node.get_children():
		_collect_blocking(child, found)


func test_licenses_dialog_opens_from_settings_and_frees_its_text() -> void:
	var more: Node = _main.get_node("%MoreScreen")
	more.emit_signal("licenses_requested")
	var dialog: LicensesDialog = _main.get("_licenses")
	assert_true(dialog.visible)
	assert_gt(dialog.block_count(), 20, "game, engine, components and license texts")
	dialog.close()
	assert_false(dialog.visible)
	assert_eq(dialog.block_count(), 0)
	# Let the freed blocks' queue_free run before the orphan check.
	await get_tree().process_frame
	await get_tree().process_frame


func test_debug_season_opens_its_shop_and_grants_tokens() -> void:
	var state: GameState = GameService.state
	var halloween: SeasonDef = GameService.content.season("halloween")
	while GameService.sim.season_id != "halloween":
		GameService.debug_next_season()
	assert_almost_eq(GameService.sim.season_mult, 1.1, 1e-9)
	var more: Node = _main.get_node("%MoreScreen")
	var entries: Dictionary = more.get("_entries")
	assert_true((entries["market"] as Control).visible, "the season shows the market entry")
	more.call("show_pane", "market")
	var pane: Node = more.get("_panes")["market"]
	var cards: Dictionary = pane.get("_cards")
	assert_true(cards.has("icon_pumpkin"))
	state.season_tokens["halloween"] = 100
	(cards["icon_pumpkin"]["action"] as TapRow).tapped.emit()
	assert_true(BlackMarket.owns_icon(state, GameService.content, "pumpkin"))
	assert_eq(Seasons.tokens(state, "halloween"), 60)
	GameService.debug_trigger_event()
	GameService.director.tick(GameService.sim, 0.5, true)
	assert_has(halloween.event_name_keys, str(GameService.director.active["name_key"]))
	GameService.catch_event()
	assert_gt(Seasons.tokens(state, "halloween"), 60)
	var keys: Array[String] = []
	for entry: Dictionary in GameService.console.entries():
		keys.append(str(entry["key"]))
	assert_has(keys, "LOG_SEASON_STARTED")
	assert_has(keys, "LOG_SEASON_TOKENS")
	GameService.set("_season_override", -1)
	GameService.update_season(false)
