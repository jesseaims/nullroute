class_name DiagnosticsPane
extends VBoxContainer
## Diagnostics (brief 8.3, also in release): FPS, frame and tick time, memory, device info,
## save state, recent log lines and a Copy button. Debug builds add the cheat tools (10.2).

signal toast_requested(text: String)

const LOG_LINES_SHOWN: int = 200

var _metrics: Label
var _log: Label


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	add_child(UiBuild.list_button("UI_DIAG_COPY", _on_copy))
	_metrics = UiBuild.label("")
	add_child(_metrics)
	if OS.is_debug_build():
		_add_debug_tools()
	add_child(UiBuild.label("UI_DIAG_LOG", ThemeBuilder.HEADER_LABEL))
	_log = UiBuild.label("", ThemeBuilder.DIM_LABEL)
	add_child(_log)


## Redraws metrics and log.
func refresh() -> void:
	_metrics.text = "\n".join(metric_lines())
	var lines: PackedStringArray = GameService.log_buffer.lines()
	_log.text = "\n".join(lines.slice(maxi(lines.size() - LOG_LINES_SHOWN, 0)))


## Everything the Copy button exports, except the log.
func metric_lines() -> PackedStringArray:
	var lines: PackedStringArray = []
	var version: String = str(ProjectSettings.get_setting("application/config/version", ""))
	var commit: String = str(ProjectSettings.get_setting("nullroute/build/commit", "dev"))
	lines.append(
		"NULLROUTE %s (%s) Godot %s" % [version, commit, Engine.get_version_info()["string"]]
	)
	(
		lines
		. append(
			(
				"fps %d  frame max %.2f ms  tick %.3f ms"
				% [
					Engine.get_frames_per_second(),
					Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
					GameService.last_tick_usec / 1000.0,
				]
			)
		)
	)
	(
		lines
		. append(
			(
				"memory %s  objects %d  nodes %d  startup %d ms"
				% [
					_memory_text(),
					Performance.get_monitor(Performance.OBJECT_COUNT),
					Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
					GameService.startup_ms,
				]
			)
		)
	)
	var settings: GameSettings = GameService.settings
	(
		lines
		. append(
			(
				"fx crt=%d%% rain=%s max_fps=%d low_cpu=%s  music=%s  haptics=%s %s"
				% [
					roundi(settings.crt_intensity * 100.0) if settings.crt_enabled() else 0,
					settings.effect_active("rain"),
					Engine.max_fps,
					OS.low_processor_usage_mode,
					Audio.music_playing(),
					settings.haptics,
					"on" if Haptics.supported() else "unsupported",
				]
			)
		)
	)
	lines.append("device %s / %s %s" % [OS.get_model_name(), OS.get_name(), OS.get_version()])
	lines.append("screen %s  locale %s" % [DisplayServer.screen_get_size(), OS.get_locale()])
	lines.append(Notifier.debug_line())
	lines.append(AppIcons.debug_line())
	lines.append(GameService.debug_season_line())
	lines.append_array(SaveManager.debug_lines())
	return lines


func _on_copy() -> void:
	var text: String = "\n".join(metric_lines()) + "\n--- engine log\n"
	text += "\n".join(GameService.log_buffer.lines())
	DisplayServer.clipboard_set(text)
	toast_requested.emit(tr("TOAST_DIAG_COPIED"))


func _add_debug_tools() -> void:
	add_child(UiBuild.label("UI_DEBUG_TOOLS", ThemeBuilder.WARNING_LABEL))
	var add_hashes: Callable = func() -> void:
		GameService.debug_add_hashes(
			GameService.sim.rate().mul_float(3600.0).add(BigNum.from_float(1e3))
		)
	add_child(UiBuild.list_button("UI_DEBUG_ADD_HASHES", add_hashes))
	var warp: Callable = func() -> void:
		var report: Dictionary = SaveManager.debug_time_warp(3600)
		toast_requested.emit(UiFormat.big(report["gain"] as BigNum))
	add_child(UiBuild.list_button("UI_DEBUG_WARP", warp))
	add_child(UiBuild.list_button("UI_DEBUG_PRESTIGE", GameService.debug_force_prestige))
	add_child(UiBuild.list_button("UI_DEBUG_SINGULARITY", GameService.debug_force_singularity))
	add_child(UiBuild.list_button("UI_DEBUG_EVENT", GameService.debug_trigger_event))
	add_child(UiBuild.list_button("UI_DEBUG_TABS", GameService.debug_unlock_tabs))
	add_child(UiBuild.list_button("UI_DEBUG_CREDITS", GameService.debug_add_credits))
	add_child(UiBuild.list_button("UI_DEBUG_NOTIFICATION", Notifier.debug_test))
	add_child(UiBuild.list_button("UI_DEBUG_SEASON", GameService.debug_next_season))


## Static memory in MB. Godot tracks it only in debug builds, so release builds show "n/a".
func _memory_text() -> String:
	var used: float = Performance.get_monitor(Performance.MEMORY_STATIC)
	if used <= 0.0:
		return "n/a (release)"
	return "%.1f MB" % (used / 1048576.0)
