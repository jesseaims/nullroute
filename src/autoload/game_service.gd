extends Node
## Owns the GameState and its Simulation, runs the fixed-step tick and exposes commands to the UI.
## UI calls these methods; results flow back through the Events bus.

const DATA_DIR: String = "res://data"
## How often unlocks and reveals are checked (they need no per-frame precision).
const DISCOVERY_INTERVAL_S: float = 0.25

var content: ContentDB
var state: GameState
var sim: Simulation
## False while the app is in the background (iOS pauses processing anyway).
var running: bool = true
## The Terminal's log (kept across state replacements).
var console: ConsoleLog = ConsoleLog.new()
var director: EventDirector
## Player preferences (loaded and stored by SaveManager).
var settings: GameSettings = GameSettings.new()
## Engine and script log lines for the Diagnostics panel.
var log_buffer: DiagLogger = DiagLogger.new()
## Duration of the last _process tick in microseconds (Diagnostics).
var last_tick_usec: int = 0

var _step: FixedStep
var _discovery_s: float = 0.0
var _revealed_count: int = 0
var _auto_buy_s: float = 0.0
var _prestige_ready_logged: bool = false
## Reasons that currently block intrusion events (modals, boot sequence...).
var _event_blockers: Dictionary[String, bool] = {}


func _ready() -> void:
	OS.add_logger(log_buffer)
	content = ContentDB.load_from_dir(DATA_DIR)
	if not content.is_valid():
		push_error("Invalid game content:\n%s" % "\n".join(content.errors))
	var balance: Balance = content.balance
	_step = FixedStep.new(
		balance.get_float("simulation.step_s", 0.1),
		balance.get_float("simulation.max_catch_up_s", 1.0)
	)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	director = EventDirector.new(content, rng)
	replace_state(GameState.new())
	Events.offline_progress.connect(_on_offline_progress)


func _exit_tree() -> void:
	OS.remove_logger(log_buffer)


func _process(delta: float) -> void:
	if not running:
		return
	var started: int = Time.get_ticks_usec()
	var steps: int = _step.advance(delta)
	var auto_buy_interval: float = content.balance.get_float("auto_buy.interval_s", 1.0)
	for i: int in steps:
		sim.tick(_step.step_s)
		_tick_events(_step.step_s)
		_auto_buy_s += _step.step_s
		if _auto_buy_s >= auto_buy_interval:
			_auto_buy_s = 0.0
			for rig_id: String in AutoBuy.run(sim):
				Events.generator_bought.emit(rig_id, 1)
	_discovery_s += delta
	if _discovery_s >= DISCOVERY_INTERVAL_S:
		_discovery_s = 0.0
		check_discoveries()
	last_tick_usec = Time.get_ticks_usec() - started


func _tick_events(dt: float) -> void:
	match director.tick(sim, dt, can_spawn_events()):
		EventDirector.SPAWNED:
			Events.intrusion_spawned.emit(director.active)
		EventDirector.EXPIRED:
			log_line("LOG_EVENT_MISSED", {}, ConsoleLog.KIND_WARNING)
			Events.intrusion_expired.emit()


## True when an intrusion event may appear (foreground, boot done, no modal open).
func can_spawn_events() -> bool:
	return running and _event_blockers.is_empty() and Disclosure.boot_done(state)


## Blocks or unblocks intrusion events for `reason` (each modal uses its own reason).
func set_event_blocker(reason: String, blocked: bool) -> void:
	if blocked:
		_event_blockers[reason] = true
	else:
		_event_blockers.erase(reason)


## Emits unlocks and reveals that happened since the last check.
func check_discoveries() -> void:
	# Badges and prestige readiness first: they unlock the MORE and EXPLOITS tabs.
	for badge: AchievementDef in Achievements.check(sim):
		log_line("LOG_BADGE_UNLOCKED", {"name_badge": badge.id}, ConsoleLog.KIND_SUCCESS)
		Events.badge_unlocked.emit(badge.id)
	Prestige.update_ready(sim)
	if not _prestige_ready_logged and state.flags.has(Prestige.FLAG_READY_AT):
		_prestige_ready_logged = true
		log_line("LOG_PRESTIGE_READY", {}, ConsoleLog.KIND_SUCCESS)
		Events.prestige_ready.emit()
	for tab: String in Disclosure.update(state, content.balance):
		log_line("LOG_TAB_UNLOCKED", {"tab_key": tab_key(tab)}, ConsoleLog.KIND_SUCCESS)
		Events.tab_unlocked.emit(tab)
	# Rigs are revealed strictly in list order (Simulation._check_reveals).
	var revealed: int = mini(state.revealed_generators.size(), content.generators.size())
	for i: int in range(_revealed_count, revealed):
		var gen: GeneratorDef = content.generators[i]
		log_line("LOG_RIG_REVEALED", {"rig_key": gen.name_key})
		Events.rig_revealed.emit(gen.id)
	_revealed_count = revealed


## Adds a console line (`args` follow the UI formatting rules in UiFormat.console_line).
func log_line(key: String, args: Dictionary = {}, kind: String = ConsoleLog.KIND_INFO) -> void:
	Events.console_line.emit(console.add(key, args, kind))


## Translation key of a tab's label.
static func tab_key(tab: String) -> String:
	match tab:
		Disclosure.TAB_RIGS:
			return "TAB_RIGS"
		Disclosure.TAB_UPGRADES:
			return "TAB_UPGRADES"
		Disclosure.TAB_EXPLOITS:
			return "TAB_EXPLOITS"
		Disclosure.TAB_MORE:
			return "TAB_MORE"
	return "TAB_TERMINAL"


## Swaps in a new state (load, import, fresh start).
func replace_state(new_state: GameState) -> void:
	state = new_state
	sim = Simulation.new(content, state)
	SecretBadges.register(sim)
	_step.reset()
	director.clear()
	_revealed_count = state.revealed_generators.size()
	_prestige_ready_logged = state.flags.has(Prestige.FLAG_READY_AT)
	record_open()
	Disclosure.update(state, content.balance)
	Events.state_replaced.emit()


## Pauses or resumes the tick. Pending frame time is dropped on resume.
func set_running(value: bool) -> void:
	running = value
	_step.reset()
	if value:
		record_open()


## Notes the local hour the app was opened at (Sleepless badge).
func record_open() -> void:
	SecretBadges.record_open(state, int(Time.get_datetime_dict_from_system().get("hour", 0)))


## Catches the intrusion event on screen. Returns the reward report ({} when none).
func catch_event() -> Dictionary:
	var report: Dictionary = director.catch_event(sim)
	if report.is_empty():
		return report
	match str(report["reward"]):
		EventsDef.REWARD_LUMP_SUM:
			log_line("LOG_EVENT_LUMP_SUM", {"gain": report["amount"]}, ConsoleLog.KIND_SUCCESS)
		EventsDef.REWARD_PRODUCTION_FRENZY:
			var values: Dictionary = {"factor": report["factor"], "time_s": report["duration_s"]}
			log_line("LOG_EVENT_PRODUCTION_FRENZY", values, ConsoleLog.KIND_SUCCESS)
		EventsDef.REWARD_TAP_FRENZY:
			var values: Dictionary = {"factor": report["factor"], "time_s": report["duration_s"]}
			log_line("LOG_EVENT_TAP_FRENZY", values, ConsoleLog.KIND_SUCCESS)
		EventsDef.REWARD_FREE_RIG:
			var gen: GeneratorDef = content.generator(str(report["rig_id"]))
			log_line("LOG_EVENT_FREE_RIG", {"rig_key": gen.name_key}, ConsoleLog.KIND_SUCCESS)
		EventsDef.REWARD_DATA_CACHE:
			log_line("LOG_EVENT_CREDITS", {"credits": report["credits"]}, ConsoleLog.KIND_SUCCESS)
	Events.intrusion_caught.emit(report)
	return report


## Buys an Exploit Tree node; returns true on success.
func buy_exploit(exploit_id: String) -> bool:
	if not sim.buy_exploit(exploit_id):
		return false
	var node: ExploitDef = content.exploit(exploit_id)
	log_line("LOG_BOUGHT_EXPLOIT", {"exploit_key": node.name_key}, ConsoleLog.KIND_SUCCESS)
	Events.exploit_bought.emit(exploit_id)
	return true


## Wipe & Reinstall. Returns the Zero-Days gained (0 when not available).
func prestige() -> int:
	var gain: int = Prestige.perform(sim, int(Time.get_unix_time_from_system()))
	if gain < 1:
		return 0
	director.clear()
	_step.reset()
	_revealed_count = state.revealed_generators.size()
	_prestige_ready_logged = false
	log_line("LOG_PRESTIGE", {"zero_days": gain}, ConsoleLog.KIND_SUCCESS)
	Events.prestiged.emit(gain)
	Events.state_replaced.emit()
	return gain


## Replaces the settings and notifies listeners (SaveManager stores them).
func apply_settings(new_settings: GameSettings) -> void:
	settings = new_settings
	Events.settings_changed.emit()


## Debug builds only: adds hashes to the current run.
func debug_add_hashes(amount: BigNum) -> void:
	state.hashes.add_in_place(amount)
	state.run_hashes.add_in_place(amount)
	state.lifetime_hashes.add_in_place(amount)


## Debug builds only: makes a reset grant at least one Zero-Day.
func debug_force_prestige() -> void:
	var needed: BigNum = content.balance.get_big("prestige.base")
	if state.run_hashes.lt(needed):
		debug_add_hashes(needed.sub(state.run_hashes))


## Debug builds only: the next intrusion event appears on the next tick.
func debug_trigger_event() -> void:
	director.clear()
	state.events_next_in_s = 0.001


## Debug builds only: unlocks every tab.
func debug_unlock_tabs() -> void:
	state.flags[Disclosure.FLAG_TABS] = Array(Disclosure.TAB_ORDER)
	for tab: String in Disclosure.TAB_ORDER:
		Events.tab_unlocked.emit(tab)


## One tap on EXECUTE.
func tap() -> BigNum:
	var gained: BigNum = sim.tap()
	Events.tapped.emit(gained)
	return gained


## Buys rigs; returns true on success.
func buy_generator(rig_id: String, quantity: int) -> bool:
	if not sim.buy_generator(rig_id, quantity):
		return false
	var gen: GeneratorDef = content.generator(rig_id)
	log_line("LOG_BOUGHT_RIG", {"qty": quantity, "rig_key": gen.name_key})
	Events.generator_bought.emit(rig_id, quantity)
	return true


## Buys an upgrade; returns true on success.
func buy_upgrade(upgrade_id: String) -> bool:
	if not sim.buy_upgrade(upgrade_id):
		return false
	var def: UpgradeDef = content.upgrade(upgrade_id)
	log_line("LOG_BOUGHT_UPGRADE", {"upgrade_key": def.name_key}, ConsoleLog.KIND_SUCCESS)
	Events.upgrade_bought.emit(upgrade_id)
	return true


## Starts overclock when ready.
func activate_overclock() -> bool:
	if not sim.activate_overclock():
		return false
	Events.overclock_activated.emit()
	return true


func _on_offline_progress(report: Dictionary) -> void:
	var gain: BigNum = report["gain"]
	if gain.is_zero():
		return
	log_line("LOG_OFFLINE", {"gain": gain, "time_s": float(report["elapsed_s"])})
