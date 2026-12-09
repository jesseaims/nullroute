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

var _step: FixedStep
var _discovery_s: float = 0.0
var _revealed_count: int = 0


func _ready() -> void:
	content = ContentDB.load_from_dir(DATA_DIR)
	if not content.is_valid():
		push_error("Invalid game content:\n%s" % "\n".join(content.errors))
	var balance: Balance = content.balance
	_step = FixedStep.new(
		balance.get_float("simulation.step_s", 0.1),
		balance.get_float("simulation.max_catch_up_s", 1.0)
	)
	replace_state(GameState.new())
	Events.offline_progress.connect(_on_offline_progress)


func _process(delta: float) -> void:
	if not running:
		return
	var steps: int = _step.advance(delta)
	for i: int in steps:
		sim.tick(_step.step_s)
	_discovery_s += delta
	if _discovery_s >= DISCOVERY_INTERVAL_S:
		_discovery_s = 0.0
		check_discoveries()


## Emits unlocks and reveals that happened since the last check.
func check_discoveries() -> void:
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
	return "TAB_TERMINAL"


## Swaps in a new state (load, import, fresh start).
func replace_state(new_state: GameState) -> void:
	state = new_state
	sim = Simulation.new(content, state)
	_step.reset()
	_revealed_count = state.revealed_generators.size()
	Disclosure.update(state, content.balance)
	Events.state_replaced.emit()


## Pauses or resumes the tick. Pending frame time is dropped on resume.
func set_running(value: bool) -> void:
	running = value
	_step.reset()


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
