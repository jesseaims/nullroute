class_name PerfProbe
extends SceneTree
## Performance check against the budget in brief 9.4, on this machine.
##
## Usage (needs a window, not --headless, so the effects really render):
##   godot --path . -s res://tools/perf_probe.gd -- [--seconds=N] [--battery-saver]
## Plays a late-game state in the main scene with every effect at its default (or with Battery
## Saver): taps 10 times a second, visits every tab and spawns an intrusion event. Reports the
## script time per frame (every node's _process, measured between a first and a last marker
## node: average, 95th percentile, worst), the engine's worst frame per second
## (Performance.TIME_PROCESS is the maximum over the last second, not an average), FPS, memory,
## node count, the size of a late-game save and the slowest offline catch-up with Cron jobs
## (Offline.apply on resume, worst of a late game away 24 h and a fresh cycle with every Kernel
## module away 4 h). Exits with code 1 when a budget is exceeded.
## Saving is switched off while it runs: the player's save and settings are not touched.
## Device numbers (iPhone) come from the Diagnostics screen, not from here.

const BUDGET_SCRIPT_MS: float = 2.0
const BUDGET_MEMORY_MB: float = 150.0
const BUDGET_SAVE_KB: float = 50.0
const BUDGET_FPS: float = 55.0
## Offline.apply with Cron jobs runs once, on launch or resume.
const BUDGET_OFFLINE_MS: float = 250.0
const WARMUP_S: float = 2.0
const TAP_EVERY_S: float = 0.1
const TAB_EVERY_S: float = 2.0
const EVENT_AT_S: float = 4.0
## Rigs owned of each kind in the late-game state.
const RIGS_EACH: int = 400

var seconds: float = 20.0
var battery_saver: bool = false

var _main: Node
var _elapsed_s: float = 0.0
var _tap_s: float = 0.0
var _tab_s: float = 0.0
var _tab: int = 0
var _event_sent: bool = false
var _samples_ms: PackedFloat32Array = []
var _frames: int = 0
var _measure_s: float = 0.0
var _started: bool = false
var _frame_start_usec: int = 0
var _worst_process_ms: float = 0.0


## Calls `callback` from _process; a priority puts it first or last in the frame.
class Marker:
	extends Node
	var callback: Callable

	func _process(delta: float) -> void:
		callback.call(delta)


func _init() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			seconds = maxf(arg.get_slice("=", 1).to_float(), 5.0)
		elif arg == "--battery-saver":
			battery_saver = true


func _process(_delta: float) -> bool:
	if not _started:
		_start()
	return false


func _on_frame_start(delta: float) -> void:
	_frame_start_usec = Time.get_ticks_usec()
	_elapsed_s += delta
	_drive(delta)


func _on_frame_end(delta: float) -> void:
	if _elapsed_s < WARMUP_S:
		return
	_frames += 1
	_measure_s += delta
	_samples_ms.append((Time.get_ticks_usec() - _frame_start_usec) / 1000.0)
	var worst: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_worst_process_ms = maxf(_worst_process_ms, worst)
	if _elapsed_s >= WARMUP_S + seconds:
		quit(_report())


func _start() -> void:
	_started = true
	var save_manager: Node = root.get_node("SaveManager")
	save_manager.set("enabled", false)
	var game: Node = root.get_node("GameService")
	var settings := GameSettings.new()
	settings.battery_saver = battery_saver
	game.call("apply_settings", settings)
	game.call("replace_state", late_game_state(game.get("content") as ContentDB))
	_main = (load("res://src/ui/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	var first := Marker.new()
	first.process_priority = -1000000
	first.callback = _on_frame_start
	root.add_child(first)
	var last := Marker.new()
	last.process_priority = 1000000
	last.callback = _on_frame_end
	root.add_child(last)


func _drive(delta: float) -> void:
	var game: Node = root.get_node("GameService")
	_tap_s += delta
	while _tap_s >= TAP_EVERY_S:
		_tap_s -= TAP_EVERY_S
		game.call("tap")
	_tab_s += delta
	if _tab_s >= TAB_EVERY_S:
		_tab_s = 0.0
		_tab = (_tab + 1) % Disclosure.TAB_ORDER.size()
		_main.call("_on_tab_selected", Disclosure.TAB_ORDER[_tab])
	if not _event_sent and _elapsed_s >= EVENT_AT_S:
		_event_sent = true
		game.call("debug_trigger_event")


func _report() -> int:
	var sorted: PackedFloat32Array = _samples_ms.duplicate()
	sorted.sort()
	var total: float = 0.0
	for value: float in sorted:
		total += value
	var count: int = maxi(sorted.size(), 1)
	var average: float = total / count
	var p95: float = (
		sorted[mini(floori(count * 0.95), sorted.size() - 1)] if sorted.size() > 0 else 0.0
	)
	var fps: float = _frames / maxf(_measure_s, 0.001)
	var memory_mb: float = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var game: Node = root.get_node("GameService")
	var doc: Dictionary = SaveCodec.encode(game.get("state") as GameState, "probe", 1)
	var save_kb: float = SaveCodec.to_text(doc).to_utf8_buffer().size() / 1024.0
	var nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var failures: int = 0
	print("perf_probe: %.0f s measured, battery_saver=%s" % [_measure_s, battery_saver])
	failures += _line("script time avg", average, BUDGET_SCRIPT_MS, "ms")
	print("  script time p95 %.3f ms, worst %.3f ms" % [p95, sorted[sorted.size() - 1]])
	print("  engine worst frame (process) %.3f ms" % _worst_process_ms)
	if battery_saver:
		print("  fps %.1f (capped at %d)" % [fps, GameSettings.FPS_BATTERY_SAVER])
	else:
		var fps_ok: bool = fps >= BUDGET_FPS
		print(
			"  %-22s %8.1f (at least %.0f) %s" % ["fps", fps, BUDGET_FPS, "ok" if fps_ok else "LOW"]
		)
		failures += 0 if fps_ok else 1
	failures += _line("static memory", memory_mb, BUDGET_MEMORY_MB, "MB")
	failures += _line("late-game save", save_kb, BUDGET_SAVE_KB, "KB")
	var content: ContentDB = game.get("content")
	failures += _line("offline cron catch-up", offline_cron_ms(content), BUDGET_OFFLINE_MS, "ms")
	print("  nodes %d" % nodes)
	print("perf_probe: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	return 0 if failures == 0 else 1


static func _line(name: String, value: float, budget: float, unit: String) -> int:
	var ok: bool = value <= budget
	print("  %-22s %8.3f %s (budget %.1f) %s" % [name, value, unit, budget, "ok" if ok else "OVER"])
	return 0 if ok else 1


## Worst time of Offline.apply with Cron jobs: a late game away 24 h (every effect, the longest
## cap) and a fresh cycle with every Kernel module away 4 h (cheap rigs: the most purchases).
static func offline_cron_ms(content: ContentDB) -> float:
	var late: GameState = late_game_state(content)
	late.operations.clear()
	var fresh := GameState.new()
	for module: ExploitDef in content.exploits_in(ContentDB.LAYER_KERNEL):
		fresh.kernel_modules[module.id] = true
	fresh.generators[content.generators[0].id] = 1
	var worst: float = 0.0
	for state: GameState in [late, fresh]:
		var sim := Simulation.new(content, state)
		var started: int = Time.get_ticks_usec()
		Offline.apply(sim, 24.0 * 3600.0)
		worst = maxf(worst, (Time.get_ticks_usec() - started) / 1000.0)
	return worst


## Everything owned, every tab open, four operations running: an upper bound for the save and
## for the screens' work.
static func late_game_state(content: ContentDB) -> GameState:
	var state := GameState.new()
	state.hashes = BigNum.from_string("1e40")
	state.lifetime_hashes = BigNum.from_string("1e45")
	state.run_hashes = BigNum.from_string("1e40")
	state.credits = 5000
	state.zero_days = 120
	state.prestiges = 6
	for gen: GeneratorDef in content.generators:
		state.generators[gen.id] = RIGS_EACH
		state.revealed_generators[gen.id] = true
	for upgrade: UpgradeDef in content.upgrades:
		state.upgrades[upgrade.id] = true
	for exploit: ExploitDef in content.exploits_in(ContentDB.LAYER_ZERO_DAY):
		state.exploits[exploit.id] = true
	for module: ExploitDef in content.exploits_in(ContentDB.LAYER_KERNEL):
		state.kernel_modules[module.id] = true
	for badge: AchievementDef in content.achievements:
		state.achievements[badge.id] = true
	state.market_items["extra_slot_1"] = 1
	state.market_items["extra_slot_2"] = 1
	var now: int = int(Time.get_unix_time_from_system())
	for i: int in 4:
		var target: OperationDef = content.operations[i]
		(
			state
			. operations
			. append(
				{
					"target": target.id,
					"tier": i % 4,
					"started_at_unix": now,
					"ends_at_unix": now + 3600,
					"announced": false,
				}
			)
		)
	Disclosure.mark_boot_done(state)
	state.flags[Disclosure.FLAG_TABS] = Array(Disclosure.TAB_ORDER)
	return state
