extends GutTest
## Screen effects in the main scene: CRT overlay lifecycle, glitch flashes, rain, screen shake,
## floating numbers, the wipe sequence and the count-up, with the Settings rules.

const MAIN_SCENE: String = "res://src/ui/main.tscn"

var _main: Control
var _old_state: GameState
var _settings_before: Dictionary


func before_each() -> void:
	_settings_before = GameService.settings.to_dict()
	_old_state = GameService.state
	var state := GameState.new()
	Disclosure.mark_boot_done(state)
	GameService.replace_state(state)
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	add_child_autofree(_main)


func after_each() -> void:
	GameService.apply_settings(GameSettings.from_dict(_settings_before))
	GameService.replace_state(_old_state)


func _apply(changes: Dictionary) -> void:
	var settings: GameSettings = GameSettings.from_dict(GameService.settings.to_dict())
	for key: String in changes:
		settings.set(key, changes[key])
	GameService.apply_settings(settings)


func _fx() -> FxDirector:
	return _main.get("_fx")


func test_crt_overlay_is_removed_at_zero_intensity() -> void:
	_apply({"crt_intensity": 0.6})
	var crt: CrtOverlay = _fx().crt
	assert_eq(crt.get_parent(), _main)
	assert_eq(crt.get_index(), _main.get_child_count() - 1, "drawn over everything")
	assert_almost_eq(float(crt.parameter("intensity")), 0.6, 0.0001)
	_apply({"crt_intensity": 0.0})
	assert_null(crt.get_parent(), "0% removes the overlay")


func test_crt_parts_follow_toggles_and_battery_saver() -> void:
	var effects: Dictionary[String, bool] = GameService.settings.effects.duplicate()
	effects["scanlines"] = false
	_apply({"crt_intensity": 0.5, "effects": effects, "battery_saver": true})
	var crt: CrtOverlay = _fx().crt
	assert_eq(float(crt.parameter("scanlines")), 0.0)
	assert_eq(float(crt.parameter("curvature")), 1.0)
	assert_eq(float(crt.parameter("flicker")), 0.0, "Battery Saver stops the flicker")
	assert_eq(float(crt.parameter("animate")), 0.0, "and freezes the noise")


func test_glitch_flash_attaches_the_overlay_while_it_runs() -> void:
	_apply({"crt_intensity": 0.0})
	var crt: CrtOverlay = _fx().crt
	Events.intrusion_spawned.emit({})
	assert_true(crt.glitching())
	assert_eq(crt.get_parent(), _main, "attached for the flash")
	await wait_seconds(CrtOverlay.GLITCH_S + 0.1)
	assert_false(crt.glitching())
	assert_null(crt.get_parent(), "removed again afterwards")


func test_reduce_motion_stops_glitch_shake_rain_and_floaters() -> void:
	_apply({"reduce_motion": true})
	Events.intrusion_spawned.emit({})
	assert_false(_fx().crt.glitching())
	Events.milestone_reached.emit("burner_laptop", 1)
	assert_false(_fx().shaking())
	assert_false((_main.get_node("%Rain") as ColorRect).visible)
	var terminal: Node = _main.get_node("%TerminalScreen")
	GameService.tap()
	assert_eq((terminal.get("_floaters") as FloaterPool).active_count(), 0)


func test_shake_moves_the_layout_and_settles() -> void:
	_apply({"reduce_motion": false})
	var layout: Control = _main.get_node("%SafeArea")
	assert_true((_main.get_node("%Rain") as ColorRect).visible)
	Events.generator_bought.emit("burner_laptop", FxDirector.SHAKE_QUANTITY, false)
	assert_true(_fx().shaking())
	await wait_seconds(FxDirector.SHAKE_S + 0.1)
	assert_false(_fx().shaking())
	assert_eq(layout.position, Vector2.ZERO)
	Events.generator_bought.emit("burner_laptop", FxDirector.SHAKE_QUANTITY, true)
	assert_false(_fx().shaking(), "Cron jobs purchases never shake")


func test_taps_spawn_floating_numbers() -> void:
	_apply({"reduce_motion": false})
	var terminal: Node = _main.get_node("%TerminalScreen")
	GameService.tap()
	assert_eq((terminal.get("_floaters") as FloaterPool).active_count(), 1)


func test_wipe_sequence_plays_after_prestige_and_is_skippable_once_seen() -> void:
	var wipe: WipeSequence = _main.get("_wipe")
	Events.prestiged.emit(3)
	assert_true(wipe.playing())
	assert_false(GameService.can_spawn_events(), "no intrusion events during the wipe")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	wipe._gui_input(release)
	assert_true(wipe.playing(), "the first time cannot be skipped")
	await wait_seconds(WipeSequence.length_s() + 0.2)
	assert_false(wipe.playing())
	assert_true(GameService.state.flags.has(WipeSequence.FLAG_SEEN))
	assert_true(GameService.can_spawn_events())
	Events.prestiged.emit(1)
	wipe._gui_input(release)
	assert_false(wipe.playing(), "a tap skips it once seen")


func test_top_bar_counts_up_to_jumps() -> void:
	_apply({"reduce_motion": false})
	var bar: TopBar = _main.get_node("%TopBar")
	GameService.state.hashes = BigNum.from_float(1000.0)
	bar.refresh()
	GameService.state.hashes = BigNum.from_string("1e9")
	bar.refresh()
	var counter: CountUp = bar.get("_hashes")
	assert_true(counter.animating())
	await wait_seconds(counter.duration_s + 0.1)
	assert_false(counter.animating())
	assert_true(counter.shown().approx_eq(GameService.state.hashes, 1e-6))


func test_settings_level_rows_step_values() -> void:
	_apply({"master_volume": 0.4})
	var pane := SettingsPane.new()
	add_child_autofree(pane)
	pane.refresh()
	var rows: VBoxContainer = pane.get("_rows")
	var master_row: HBoxContainer = null
	for child: Node in rows.get_children():
		if child is HBoxContainer:
			master_row = child
			break
	assert_not_null(master_row, "the first level row is the master volume")
	(master_row.get_child(2) as TapRow).tapped.emit()
	assert_almost_eq(GameService.settings.master_volume, 0.5, 0.0001, "+ steps up by 10%")
	pane.refresh()
	for child: Node in rows.get_children():
		if child is HBoxContainer:
			master_row = child
			break
	(master_row.get_child(0) as TapRow).tapped.emit()
	assert_almost_eq(GameService.settings.master_volume, 0.4, 0.0001, "- steps down by 10%")
	# Let the rebuilt rows' queue_free run before the orphan check.
	await get_tree().process_frame
	await get_tree().process_frame
