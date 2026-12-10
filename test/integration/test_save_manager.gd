extends GutTest
## SaveManager + GameService together, on a scratch directory (never the real save).

const DIR: String = "user://gut_save_manager"
const HOUR: int = 3600

var _old_store: SaveStore
var _old_legacy: String
var _old_state: GameState


func before_each() -> void:
	_wipe(DIR)
	_old_store = SaveManager.store
	_old_legacy = SaveManager.legacy_skeleton_path
	_old_state = GameService.state
	SaveManager.store = SaveStore.new(DIR)
	SaveManager.legacy_skeleton_path = DIR.path_join("no_legacy.json")
	SaveManager.enabled = true
	SaveManager.load_blocked = false


func after_each() -> void:
	SaveManager.store = _old_store
	SaveManager.legacy_skeleton_path = _old_legacy
	SaveManager.load_blocked = false
	GameService.replace_state(_old_state)
	_wipe(DIR)


func _wipe(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub: String in DirAccess.get_directories_at(path):
		_wipe(path.path_join(sub))
	for file_name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file_name))
	DirAccess.remove_absolute(path)


func _write_doc(state: GameState, saved_at: int) -> void:
	SaveManager.store.write(SaveCodec.to_text(SaveCodec.encode(state, "0.1.0", saved_at)))


func _put(file_name: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var file: FileAccess = FileAccess.open(DIR.path_join(file_name), FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_fresh_start_creates_a_save() -> void:
	var result: Dictionary = SaveManager.load_game()
	assert_false(result.get("ok", false), "nothing to load")
	assert_true(SaveManager.store.has_any_save())
	assert_true(GameService.state.hashes.is_zero())
	assert_gt(GameService.state.run_started_at_unix, 0)


func test_save_then_load_round_trip() -> void:
	SaveManager.load_game()
	GameService.state.hashes = BigNum.from_float(1000.0)
	GameService.state.taps_total = 12
	assert_true(SaveManager.save_now("test"))
	GameService.replace_state(GameState.new())
	var result: Dictionary = SaveManager.load_game()
	assert_true(result["ok"])
	assert_eq(GameService.state.taps_total, 12)
	assert_almost_eq(GameService.state.hashes.to_float(), 1000.0, 1e-6)


func test_offline_progress_on_load() -> void:
	var state := GameState.new()
	state.generators["burner_laptop"] = 10
	var sim := Simulation.new(GameService.content, state)
	var rate: float = sim.idle_rate().to_float()
	_write_doc(state, SaveManager.now_unix() - HOUR)
	watch_signals(Events)
	SaveManager.load_game()
	assert_signal_emitted(Events, "offline_progress")
	var efficiency: float = GameService.content.balance.get_float("offline.efficiency")
	var expected: float = rate * HOUR * efficiency
	assert_almost_eq(GameService.state.hashes.to_float(), expected, expected * 0.01 + 1.0)


func test_operations_survive_restart_and_offline_time() -> void:
	SaveManager.load_game()
	var state: GameState = GameService.state
	state.generators["burner_laptop"] = 10
	state.lifetime_hashes = BigNum.from_float(1e7)
	state.hashes = BigNum.from_float(1e7)
	GameService.sim.mark_dirty()
	assert_true(GameService.start_operation("helix_biolabs", 0))
	var ends: int = int(state.operations[0]["ends_at_unix"])
	assert_true(SaveManager.save_now("test"))
	# The app closes for two hours: the save is now two hours old.
	var saved: GameState = SaveCodec.state_from_dict(SaveCodec.state_to_dict(state))
	for slot: Dictionary in saved.operations:
		slot["started_at_unix"] = int(slot["started_at_unix"]) - 2 * HOUR
		slot["ends_at_unix"] = int(slot["ends_at_unix"]) - 2 * HOUR
	_write_doc(saved, SaveManager.now_unix() - 2 * HOUR)
	GameService.replace_state(GameState.new())
	watch_signals(Events)
	SaveManager.load_game()
	assert_eq(GameService.state.operations.size(), 1, "the operation survived the restart")
	assert_eq(int(GameService.state.operations[0]["ends_at_unix"]), ends - 2 * HOUR)
	var report: Dictionary = SaveManager.last_offline_report
	assert_eq(report.get("operations_finished", 0), 1, "finished while the app was closed")
	GameService.check_discoveries()
	assert_signal_emitted(Events, "operation_finished")
	var credits: int = GameService.state.credits
	var collected: Dictionary = GameService.collect_operation(0)
	assert_gt(int(collected["credits"]), 0)
	assert_eq(GameService.state.credits, credits + int(collected["credits"]))
	assert_eq(GameService.state.operations_done, 1)


func test_debug_time_warp_moves_operations() -> void:
	SaveManager.load_game()
	var state: GameState = GameService.state
	state.generators["burner_laptop"] = 10
	state.lifetime_hashes = BigNum.from_float(1e7)
	state.hashes = BigNum.from_float(1e7)
	GameService.sim.mark_dirty()
	assert_true(GameService.start_operation("helix_biolabs", 1))
	var now: int = SaveManager.now_unix()
	assert_false(Operations.is_finished(state.operations[0], now))
	var report: Dictionary = SaveManager.debug_time_warp(HOUR)
	assert_true(Operations.is_finished(state.operations[0], now))
	assert_eq(report["operations_finished"], 1)


func test_clock_moved_back_gives_no_offline_gain() -> void:
	var state := GameState.new()
	state.generators["burner_laptop"] = 10
	_write_doc(state, SaveManager.now_unix() + 10 * HOUR)
	SaveManager.load_game()
	assert_true(GameService.state.hashes.is_zero())


func test_corrupted_save_recovers_from_backup() -> void:
	var state := GameState.new()
	state.taps_total = 5
	_write_doc(state, SaveManager.now_unix())
	_write_doc(state, SaveManager.now_unix())
	_put(SaveStore.SAVE_FILE, "{oops")
	watch_signals(Events)
	var result: Dictionary = SaveManager.load_game()
	assert_true(result["ok"])
	assert_signal_emitted_with_parameters(Events, "save_recovered", ["save.bak1"])
	assert_eq(GameService.state.taps_total, 5)


func test_unreadable_saves_block_autosave_until_fresh_start() -> void:
	_put(SaveStore.SAVE_FILE, "{oops")
	watch_signals(Events)
	SaveManager.load_game()
	assert_signal_emitted(Events, "save_load_failed")
	assert_true(SaveManager.load_blocked)
	assert_false(SaveManager.save_now("autosave"), "blocked")
	assert_eq(FileAccess.get_file_as_string(DIR.path_join(SaveStore.SAVE_FILE)), "{oops")
	SaveManager.start_fresh_confirmed()
	assert_false(SaveManager.load_blocked)
	var kept: bool = false
	for sub: String in DirAccess.get_directories_at(DIR):
		var copy: String = DIR.path_join(sub).path_join(SaveStore.SAVE_FILE)
		kept = kept or FileAccess.get_file_as_string(copy) == "{oops"
	assert_true(kept, "unreadable file copied aside")
	assert_true(SaveManager.load_game()["ok"])


func test_legacy_skeleton_is_migrated_on_first_launch() -> void:
	var legacy_path: String = DIR.path_join("skeleton_save.json")
	_put("skeleton_save.json", '{"schema_version": 1, "taps": 57}')
	SaveManager.legacy_skeleton_path = legacy_path
	SaveManager.load_game()
	assert_eq(GameService.state.taps_total, 57)
	assert_almost_eq(GameService.state.hashes.to_float(), 57.0, 1e-9)
	assert_true(SaveManager.store.has_any_save())


func test_export_and_import() -> void:
	SaveManager.load_game()
	GameService.state.taps_total = 77
	var exported: String = SaveManager.export_save()
	assert_true(FileAccess.file_exists(DIR.path_join(SaveStore.EXPORT_FILE)))
	assert_true(GameService.state.flags.has(BackupReminder.FLAG_LAST_EXPORT))
	GameService.state.taps_total = 1
	SaveManager.save_now("test")
	var preview: Dictionary = SaveManager.preview_import(exported)
	assert_true(preview["ok"])
	assert_true(preview.has("preview"))
	assert_true(SaveManager.confirm_import(preview))
	assert_eq(GameService.state.taps_total, 77)
	var before: String = FileAccess.get_file_as_string(DIR.path_join(SaveStore.PRE_IMPORT_FILE))
	assert_eq((SaveCodec.decode_text(before)["state"] as GameState).taps_total, 1)
	assert_false(SaveManager.confirm_import(SaveManager.preview_import("garbage")))


func test_upgrade_purchase_triggers_a_save() -> void:
	SaveManager.load_game()
	watch_signals(Events)
	Events.upgrade_bought.emit("any_upgrade")
	assert_signal_emitted_with_parameters(Events, "save_written", ["purchase"])


func test_market_purchase_and_theme_change_trigger_a_save() -> void:
	SaveManager.load_game()
	watch_signals(Events)
	Events.market_item_bought.emit("any_item")
	assert_signal_emitted_with_parameters(Events, "save_written", ["market"])
	Events.theme_changed.emit()
	assert_signal_emitted_with_parameters(Events, "save_written", ["theme"])


func test_wall_clock_gap_applies_offline_once() -> void:
	var state := GameState.new()
	state.generators["burner_laptop"] = 10
	_write_doc(state, SaveManager.now_unix())
	SaveManager.load_game()
	var start: int = SaveManager.now_unix()
	assert_true(SaveManager.catch_up(start + 2).is_empty(), "short gap is a normal frame")
	var before: float = GameService.state.hashes.to_float()
	var report: Dictionary = SaveManager.catch_up(start + 2 + 120)
	assert_false(report.is_empty())
	assert_almost_eq(float(report["elapsed_s"]), 120.0, 1e-9)
	assert_gt(GameService.state.hashes.to_float(), before)
	assert_true(SaveManager.catch_up(start + 2 + 121).is_empty(), "not applied twice")


func test_debug_lines_describe_the_save() -> void:
	SaveManager.load_game()
	var text: String = "\n".join(SaveManager.debug_lines())
	assert_string_contains(text, "load ok=")
	assert_string_contains(text, "save.json")
