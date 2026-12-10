class_name TerminalScreen
extends VBoxContainer
## Terminal tab (brief 8.3): console log, next goal, quick buy, the Overclock meter and button,
## and the EXECUTE tap area. Holding EXECUTE auto-taps at tap.auto_tap_rate after a short delay.

const REFRESH_INTERVAL_S: float = 0.1
## Advice (next goal, quick buy) previews many purchases: refresh it less often.
const ADVICE_INTERVAL_S: float = 0.5
const HOLD_DELAY_S: float = 0.4
const HINT_HOLD: String = "hold_to_auto_tap"
## Manual taps before the hold hint appears.
const HINT_AFTER_TAPS: int = 12
const HINT_OVERCLOCK: String = "overclock_ready"
## Overclock button pulse when ready (skipped with Reduce Motion).
const PULSE_SPEED: float = 5.0
const PULSE_DEPTH: float = 0.35
## Typewriter speed of the newest console line (skipped by a tap and by Reduce Motion).
const TYPE_CHARS_PER_S: float = 60.0
## Floating "+N" labels per second at most (the pool would recycle faster ones early).
const FLOATERS_PER_S: float = 12.0
## Console lines drawn with a "$ " prompt, as commands the player ran.
const COMMAND_KEYS: PackedStringArray = [
	"LOG_BOUGHT_RIG", "LOG_BOUGHT_UPGRADE", "LOG_BOUGHT_EXPLOIT", "LOG_MARKET_BOUGHT"
]

var _holding: bool = false
var _held_s: float = 0.0
var _auto_tap: FixedStep = FixedStep.new()
var _session_taps: int = 0
var _quick_buy: Dictionary = {}
var _refresh_s: float = 0.0
var _advice_s: float = ADVICE_INTERVAL_S
var _pulse_t: float = 0.0
## Characters shown while the newest line is typed out; -1 when everything is shown.
var _typed: float = -1.0
var _floaters := FloaterPool.new()
var _floater_limit := RateLimiter.new(FLOATERS_PER_S)

@onready var _console: RichTextLabel = %Console
@onready var _next_goal_label: Label = %NextGoalLabel
@onready var _quick_buy_button: Button = %QuickBuyButton
@onready var _hint_label: Label = %HintLabel
@onready var _execute_button: Button = %ExecuteButton
@onready var _overclock_bar: ProgressBar = %OverclockBar
@onready var _overclock_status: Label = %OverclockStatus
@onready var _overclock_button: Button = %OverclockButton


func _ready() -> void:
	var rate: float = GameService.content.balance.get_float("tap.auto_tap_rate")
	_auto_tap = FixedStep.new(1.0 / maxf(rate, 1.0), 1.0)
	_overclock_bar.max_value = GameService.content.balance.get_float("overclock.meter_max")
	_overclock_button.pressed.connect(_on_overclock)
	_execute_button.button_down.connect(_on_execute_down)
	_execute_button.button_up.connect(_on_execute_up)
	_quick_buy_button.pressed.connect(_on_quick_buy)
	for button: BaseButton in [_execute_button, _quick_buy_button, _overclock_button]:
		PressFx.attach(button)
	_execute_button.add_child(_floaters)
	Events.tapped.connect(_on_tapped)
	Events.console_line.connect(func(_entry: Dictionary) -> void: redraw_console(true))
	_console.gui_input.connect(_on_console_input)
	Events.state_replaced.connect(refresh)
	Events.settings_changed.connect(redraw_console, CONNECT_DEFERRED)
	redraw_console()
	refresh()
	visibility_changed.connect(_on_visibility_changed)


func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		_advice_s = ADVICE_INTERVAL_S
		refresh()


func _process(delta: float) -> void:
	if _holding:
		_held_s += delta
		if _held_s >= HOLD_DELAY_S:
			for i: int in _auto_tap.advance(delta):
				GameService.tap()
			if not Disclosure.hint_seen(GameService.state, HINT_HOLD):
				Disclosure.mark_hint(GameService.state, HINT_HOLD)
				_hint_label.hide()
	if not is_visible_in_tree():
		return
	_type_out(delta)
	_animate_overclock(delta)
	_refresh_s += delta
	_advice_s += delta
	if _refresh_s >= REFRESH_INTERVAL_S:
		_refresh_s = 0.0
		refresh()


## Redraws the goal, quick buy and hint from GameService.
func refresh() -> void:
	var sim: Simulation = GameService.sim
	var rigs_open: bool = Disclosure.is_unlocked(GameService.state, Disclosure.TAB_RIGS)
	_next_goal_label.visible = rigs_open
	_quick_buy_button.visible = rigs_open
	if rigs_open and _advice_s >= ADVICE_INTERVAL_S:
		_advice_s = 0.0
		_quick_buy = Advisor.quick_buy(sim)
		_next_goal_label.text = _goal_text(Advisor.next_goal(sim))
	if rigs_open:
		_quick_buy_button.disabled = _quick_buy.is_empty() or not _affordable(_quick_buy)
		_quick_buy_button.text = _quick_buy_text()
	_refresh_overclock()


func _refresh_overclock() -> void:
	var state: GameState = GameService.state
	var balance: Balance = GameService.content.balance
	_overclock_bar.value = state.overclock_meter
	var ready: bool = Overclock.can_activate(state, balance)
	_overclock_button.disabled = not ready
	# The overclock becomes the one filled action on the screen only while it can fire.
	_overclock_button.theme_type_variation = ThemeBuilder.PRIMARY_BUTTON if ready else ""
	var status: String = tr("UI_OVERCLOCK_CHARGE")
	if Overclock.is_active(state):
		var left: float = state.buff_remaining(Overclock.BUFF_ID)
		status = tr("UI_OVERCLOCK_ACTIVE").format({"time": UiFormat.duration(left)})
	elif state.overclock_cooldown_s > 0.0:
		var cooldown: String = UiFormat.duration(state.overclock_cooldown_s)
		status = tr("UI_OVERCLOCK_COOLDOWN").format({"time": cooldown})
	elif ready:
		status = tr("UI_OVERCLOCK_READY")
		if not Disclosure.hint_seen(state, HINT_OVERCLOCK):
			Disclosure.mark_hint(state, HINT_OVERCLOCK)
			GameService.log_line("LOG_HINT_OVERCLOCK", {}, ConsoleLog.KIND_SUCCESS)
	if _overclock_status.text != status:
		_overclock_status.text = status


func _animate_overclock(delta: float) -> void:
	if _overclock_button.disabled or GameService.settings.reduce_motion:
		_overclock_button.modulate.a = 1.0
		return
	_pulse_t += delta
	_overclock_button.modulate.a = 1.0 - PULSE_DEPTH * (0.5 + 0.5 * sin(_pulse_t * PULSE_SPEED))


func _on_overclock() -> void:
	GameService.activate_overclock()
	_refresh_overclock()


## Rebuilds the console text from GameService.console.
## Redraws the log; with `type_last` the newest line is typed out letter by letter.
func redraw_console(type_last: bool = false) -> void:
	var lines: PackedStringArray = []
	var last_length: int = 0
	for entry: Dictionary in GameService.console.entries():
		var kind: String = str(entry["kind"])
		var color: Color = ThemeBuilder.color_for_kind(ThemeBuilder.current_colors, kind)
		var body: String = UiFormat.console_line(entry)
		# Purchases read as commands that ran: "$ acquired 10x Rack Server".
		var prompt: String = "$ " if str(entry["key"]) in COMMAND_KEYS else "> "
		last_length = prompt.length() + body.length()
		lines.append(
			(
				"[color=#%s]%s[/color][color=#%s]%s[/color]"
				% [_prompt_color(prompt), prompt, color.to_html(false), body.replace("[", "[lb]")]
			)
		)
	_console.text = "\n".join(lines)
	_typed = -1.0
	if type_last and is_visible_in_tree() and not GameService.settings.reduce_motion:
		_typed = float(maxi(_console.get_total_character_count() - last_length, 0))
	_console.visible_characters = int(_typed)


func _prompt_color(prompt: String) -> String:
	var colors: Dictionary = ThemeBuilder.current_colors
	var key: String = "accent" if prompt == "$ " else "dim"
	return (colors.get(key, Color.WHITE) as Color).to_html(false)


func _type_out(delta: float) -> void:
	if _typed < 0.0:
		return
	_typed += delta * TYPE_CHARS_PER_S
	if _typed >= _console.get_total_character_count():
		_typed = -1.0
	_console.visible_characters = int(_typed)


func _on_console_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and _typed >= 0.0:
		_typed = -1.0
		_console.visible_characters = -1


func _on_execute_down() -> void:
	_holding = true
	_held_s = 0.0
	_auto_tap.reset()
	GameService.tap()
	Haptics.play(HapticPatterns.TICK)
	_session_taps += 1
	var seen: bool = Disclosure.hint_seen(GameService.state, HINT_HOLD)
	if not seen and _session_taps >= HINT_AFTER_TAPS:
		_hint_label.show()


func _on_execute_up() -> void:
	_holding = false


func _on_tapped(amount: BigNum) -> void:
	if not is_visible_in_tree() or not GameService.settings.motion_enabled():
		return
	if _floater_limit.allow(Time.get_ticks_msec() / 1000.0):
		_floaters.spawn("+" + UiFormat.big(amount))


func _on_quick_buy() -> void:
	if _quick_buy.is_empty():
		return
	if _quick_buy["kind"] == Advisor.KIND_RIG:
		GameService.buy_generator(str(_quick_buy["id"]), 1)
	else:
		GameService.buy_upgrade(str(_quick_buy["id"]))
	_advice_s = ADVICE_INTERVAL_S
	refresh()


func _affordable(pick: Dictionary) -> bool:
	return GameService.state.hashes.ge(pick["cost"] as BigNum)


func _quick_buy_text() -> String:
	if _quick_buy.is_empty():
		return tr("UI_QUICK_BUY_NONE")
	return tr("UI_QUICK_BUY").format(
		{"name": _name_of(_quick_buy), "cost": UiFormat.big(_quick_buy["cost"] as BigNum)}
	)


func _goal_text(goal: Dictionary) -> String:
	if goal.is_empty():
		return ""
	var name: String = _name_of(goal) if bool(goal["revealed"]) else tr("UI_RIG_LOCKED")
	var values: Dictionary = {
		"name": name,
		"cost": UiFormat.big(goal["cost"] as BigNum),
		"eta": UiFormat.duration(float(goal["eta_s"])),
	}
	var eta: float = goal["eta_s"]
	if is_zero_approx(eta):
		return tr("UI_NEXT_GOAL_READY").format(values)
	if is_inf(eta):
		return tr("UI_NEXT_GOAL_NO_ETA").format(values)
	return tr("UI_NEXT_GOAL").format(values)


func _name_of(pick: Dictionary) -> String:
	if pick["kind"] == Advisor.KIND_RIG:
		return tr(GameService.content.generator(str(pick["id"])).name_key)
	return tr(GameService.content.upgrade(str(pick["id"])).name_key)
