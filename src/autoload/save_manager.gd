extends Node
## Persistence glue: load on start (with offline progress), autosave, lifecycle saves,
## failure handling, export/import.
##
## iOS can kill a backgrounded app at any time and gives ~5 s after APPLICATION_PAUSED, so
## the save on pause is synchronous and small. Time spent suspended is detected from the wall
## clock (a gap between frames longer than GAP_THRESHOLD_S), so offline progress does not
## depend on which lifecycle notifications the platform delivers. Every failed load keeps all
## files untouched and blocks autosave until the player retries, imports, or starts fresh.
## In headless runs (tests, tools) saving is disabled unless NULLROUTE_SAVE_DIR points to a
## scratch directory, so tools never touch the real save.

const DEFAULT_SAVE_DIR: String = "user://saves"
const SAVE_DIR_ENV: String = "NULLROUTE_SAVE_DIR"
const LEGACY_SKELETON_PATH: String = "user://skeleton_save.json"
## A wall-clock gap between frames longer than this is treated as time spent suspended.
const GAP_THRESHOLD_S: int = 5
## Diagnostics log kept next to the saves (last DIAG_MAX_LINES lines).
const DIAG_FILE: String = "diag.log"
const DIAG_MAX_LINES: int = 40
## Player preferences, stored apart from the save so imports never change them.
const SETTINGS_FILE: String = "settings.json"

var store: SaveStore
## True when saves exist but none could be loaded; autosave is off until resolved.
var load_blocked: bool = false
## False in headless runs without NULLROUTE_SAVE_DIR.
var enabled: bool = true
## Result of the last load attempt (source file, failures, migration info).
var last_load_report: Dictionary = {}
var last_save_unix: int = 0
## Phase 0 skeleton save, migrated on first launch when no other save exists.
var legacy_skeleton_path: String = LEGACY_SKELETON_PATH
var last_save_reason: String = ""
## Empty when the last save succeeded.
var last_save_error: String = ""
## Report of the last offline gain applied (load or resume).
var last_offline_report: Dictionary = {}

var _since_save_s: float = 0.0
var _last_frame_unix: int = 0


func _ready() -> void:
	var dir: String = OS.get_environment(SAVE_DIR_ENV)
	if dir.is_empty():
		dir = DEFAULT_SAVE_DIR
		enabled = DisplayServer.get_name() != "headless"
	store = SaveStore.new(dir)
	Events.upgrade_bought.connect(func(_upgrade_id: String) -> void: save_now("purchase"))
	Events.exploit_bought.connect(func(_exploit_id: String) -> void: save_now("exploit"))
	Events.prestiged.connect(func(_zero_days: int) -> void: save_now("prestige"))
	Events.singularity_performed.connect(func(_fragments: int) -> void: save_now("singularity"))
	Events.market_item_bought.connect(func(_item_id: String) -> void: save_now("market"))
	Events.theme_changed.connect(func() -> void: save_now("theme"))
	Events.settings_changed.connect(save_settings)
	if enabled:
		load_settings()
		_diag("start")
		load_game()
		_self_test()


func _process(delta: float) -> void:
	catch_up(now_unix())
	_since_save_s += delta
	var interval: float = GameService.content.balance.get_float("save.autosave_interval_s", 10.0)
	if _since_save_s >= interval:
		save_now("autosave")


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_diag("paused")
			save_now("pause")
		NOTIFICATION_APPLICATION_RESUMED:
			_diag("resumed")
			catch_up(now_unix())
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_diag("focus_out")
			save_now("focus_out")
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_diag("focus_in")
			catch_up(now_unix())
		NOTIFICATION_WM_CLOSE_REQUEST:
			_diag("quit")
			save_now("quit")


## Applies offline progress when the wall clock jumped since the last frame (the app was
## suspended). Returns the report, or an empty dictionary when nothing was applied.
func catch_up(now: int) -> Dictionary:
	var gap: int = now - _last_frame_unix
	var previous: int = _last_frame_unix
	_last_frame_unix = now
	if previous <= 0 or gap <= GAP_THRESHOLD_S or load_blocked:
		return {}
	GameService.set_running(true)
	return _apply_offline(gap, "resume")


## Wall-clock time (seconds since the Unix epoch).
func now_unix() -> int:
	return int(Time.get_unix_time_from_system())


## Loads the save (or a backup, or the Phase 0 skeleton save) and applies offline progress.
func load_game() -> Dictionary:
	var result: Dictionary = store.load_first_valid(SaveCodec.decode_text)
	last_load_report = result
	_diag(
		(
			"load ok=%s source=%s failures=%d"
			% [
				result.get("ok", false),
				result.get("source", ""),
				(result["failures"] as Array).size()
			]
		)
	)
	if bool(result.get("ok", false)):
		load_blocked = false
		_adopt(
			result["state"] as GameState, int((result["doc"] as Dictionary).get("saved_at_unix", 0))
		)
		if str(result.get("source", "")) != SaveStore.SAVE_FILE:
			Events.save_recovered.emit(str(result["source"]))
		return result
	if store.has_any_save():
		load_blocked = true
		Events.save_load_failed.emit(result)
		return result
	var fresh := GameState.new()
	fresh.run_started_at_unix = now_unix()
	if FileAccess.file_exists(legacy_skeleton_path):
		var legacy: Dictionary = SaveCodec.decode_text(
			FileAccess.get_file_as_string(legacy_skeleton_path)
		)
		if bool(legacy.get("ok", false)):
			fresh = legacy["state"] as GameState
			fresh.run_started_at_unix = now_unix()
			last_load_report = {"ok": true, "source": "legacy_skeleton"}
			_diag("migrated legacy skeleton save")
	_adopt(fresh, 0)
	save_now("first_launch")
	return last_load_report


## Writes the save now. Returns false when blocked, disabled, or the write failed.
func save_now(reason: String) -> bool:
	_since_save_s = 0.0
	if load_blocked or not enabled:
		return false
	var doc: Dictionary = SaveCodec.encode(GameService.state, _app_version(), now_unix())
	var err: Error = store.write(SaveCodec.to_text(doc))
	last_save_reason = reason
	if err != OK:
		last_save_error = error_string(err)
		_diag("save %s FAILED: %s" % [reason, last_save_error])
		Events.save_failed.emit(last_save_error)
		return false
	last_save_error = ""
	if reason != "autosave":
		_diag("save " + reason)
	last_save_unix = now_unix()
	Events.save_written.emit(reason)
	return true


## Retries loading after a failure (e.g. after fixing files by hand).
func retry_load() -> Dictionary:
	return load_game()


## After an explicit confirmation: starts a new game. Unreadable files are first copied to a
## timestamped folder, so nothing is ever lost.
func start_fresh_confirmed() -> void:
	var quarantine: String = store.dir_path.path_join("unreadable_%d" % now_unix())
	DirAccess.make_dir_recursive_absolute(quarantine)
	for candidate: Dictionary in store.candidates():
		var file: FileAccess = FileAccess.open(
			quarantine.path_join(str(candidate["name"])), FileAccess.WRITE
		)
		if file != null:
			file.store_string(str(candidate["text"]))
			file.close()
	load_blocked = false
	var fresh := GameState.new()
	fresh.run_started_at_unix = now_unix()
	_adopt(fresh, 0)
	save_now("fresh_start")


## Loads the settings file into GameService.settings (defaults when missing or invalid).
func load_settings() -> void:
	var path: String = store.dir_path.path_join(SETTINGS_FILE)
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		GameService.settings = GameSettings.from_dict(parsed)


## Writes GameService.settings to the settings file.
func save_settings() -> void:
	if not enabled:
		return
	DirAccess.make_dir_recursive_absolute(store.dir_path)
	var file: FileAccess = FileAccess.open(
		store.dir_path.path_join(SETTINGS_FILE), FileAccess.WRITE
	)
	if file == null:
		_diag("settings save FAILED")
		return
	file.store_string(JSON.stringify(GameService.settings.to_dict(), "  "))
	file.close()


## Debug builds only: applies `seconds` of offline time through the real offline path.
## Operations run on the wall clock, so their times move back by `seconds` as well.
func debug_time_warp(seconds: int) -> Dictionary:
	for slot: Dictionary in GameService.state.operations:
		slot["started_at_unix"] = int(slot["started_at_unix"]) - seconds
		slot["ends_at_unix"] = int(slot["ends_at_unix"]) - seconds
	return _apply_offline(seconds, "debug")


## Saves, then returns the export string (also written to a file in the save folder).
func export_save() -> String:
	BackupReminder.record_export(GameService.state.flags, now_unix())
	var doc: Dictionary = SaveCodec.encode(GameService.state, _app_version(), now_unix())
	var text: String = SaveCodec.export_string(doc)
	store.write_export(text)
	save_now("export")
	return text


## Decodes an export string and adds a "preview" for the confirmation dialog.
func preview_import(text: String) -> Dictionary:
	var result: Dictionary = SaveCodec.import_string(text)
	if bool(result.get("ok", false)):
		result["preview"] = SaveCodec.preview(result["doc"] as Dictionary)
	return result


## Applies a previewed import after confirmation. The current save is backed up first.
func confirm_import(result: Dictionary) -> bool:
	if not bool(result.get("ok", false)):
		return false
	store.backup_before_import()
	load_blocked = false
	_adopt(result["state"] as GameState, 0)
	return save_now("import")


func _adopt(state: GameState, saved_at_unix: int) -> void:
	BackupReminder.record_first_launch(state.flags, now_unix())
	GameService.replace_state(state)
	_last_frame_unix = now_unix()
	if saved_at_unix > 0:
		_apply_offline(now_unix() - saved_at_unix, "load")
	if BackupReminder.should_show(state.flags, now_unix(), GameService.content.balance):
		Events.backup_reminder_due.emit()


## Human-readable state for the diagnostics panel.
func debug_lines() -> PackedStringArray:
	var lines: PackedStringArray = []
	lines.append("dir: " + ProjectSettings.globalize_path(store.dir_path))
	lines.append("enabled=%s blocked=%s" % [enabled, load_blocked])
	var source: String = str(last_load_report.get("source", ""))
	lines.append("load ok=%s source=%s" % [last_load_report.get("ok", false), source])
	for failure: Variant in last_load_report.get("failures", []):
		lines.append("  fail " + str(failure))
	var save_age: int = now_unix() - last_save_unix if last_save_unix > 0 else -1
	lines.append("save: %s %ds ago %s" % [last_save_reason, save_age, last_save_error])
	if not last_offline_report.is_empty():
		(
			lines
			. append(
				(
					"offline: %ds gain=%s"
					% [
						int(float(last_offline_report["elapsed_s"])),
						NumberFormat.format(last_offline_report["gain"] as BigNum),
					]
				)
			)
		)
	var files: PackedStringArray = []
	if DirAccess.dir_exists_absolute(store.dir_path):
		for file_name: String in DirAccess.get_files_at(store.dir_path):
			var size: int = FileAccess.get_file_as_bytes(store.path_of(file_name)).size()
			files.append("%s(%d)" % [file_name, size])
	lines.append("files: " + ", ".join(files))
	lines.append("--- log")
	lines.append_array(_read_diag())
	return lines


## Encodes and decodes the current state in memory and logs the outcome (device diagnostics).
func _self_test() -> void:
	var text: String = SaveCodec.to_text(SaveCodec.encode(GameService.state, _app_version(), 1))
	var result: Dictionary = SaveCodec.decode_text(text)
	_diag("selftest ok=%s %s" % [result["ok"], result["message"]])


func _apply_offline(elapsed_s: int, origin: String) -> Dictionary:
	var report: Dictionary = Offline.apply(GameService.sim, elapsed_s)
	report["origin"] = origin
	report["buffs_paused"] = GameService.state.buffs.size()
	var now: int = now_unix()
	report["operations_finished"] = Operations.finished_between(
		GameService.state, now - elapsed_s, now
	)
	GameService.record_open()
	last_offline_report = report
	_diag(
		(
			"offline %s %ds gain=%s cron=%d"
			% [
				origin,
				elapsed_s,
				NumberFormat.format(report["gain"] as BigNum),
				int(report["cron_units"]),
			]
		)
	)
	Events.offline_progress.emit(report)
	return report


func _read_diag() -> PackedStringArray:
	var path: String = store.path_of(DIAG_FILE)
	if not FileAccess.file_exists(path):
		return PackedStringArray()
	return FileAccess.get_file_as_string(path).strip_edges().split("\n")


func _diag(message: String) -> void:
	if not enabled:
		return
	var stamp: String = Time.get_datetime_string_from_unix_time(now_unix(), true).substr(11)
	var lines: PackedStringArray = _read_diag()
	lines.append("%s %s" % [stamp, message])
	if lines.size() > DIAG_MAX_LINES:
		lines = lines.slice(lines.size() - DIAG_MAX_LINES)
	DirAccess.make_dir_recursive_absolute(store.dir_path)
	var file: FileAccess = FileAccess.open(store.path_of(DIAG_FILE), FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(lines) + "\n")
		file.close()


func _app_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
