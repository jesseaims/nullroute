class_name TerminalScreen
extends VBoxContainer
## Terminal tab (brief 8.3): console log, next goal, quick buy and the EXECUTE tap area.
## Holding EXECUTE auto-taps at tap.auto_tap_rate after a short delay.

const REFRESH_INTERVAL_S: float = 0.1
## Advice (next goal, quick buy) previews many purchases: refresh it less often.
const ADVICE_INTERVAL_S: float = 0.5
const HOLD_DELAY_S: float = 0.4
const HINT_HOLD: String = "hold_to_auto_tap"
## Manual taps before the hold hint appears.
const HINT_AFTER_TAPS: int = 12

var _holding: bool = false
var _held_s: float = 0.0
var _auto_tap: FixedStep = FixedStep.new()
var _session_taps: int = 0
var _quick_buy: Dictionary = {}
var _refresh_s: float = 0.0
var _advice_s: float = ADVICE_INTERVAL_S
var _colors: Dictionary = {}

@onready var _console: RichTextLabel = %Console
@onready var _next_goal_label: Label = %NextGoalLabel
@onready var _quick_buy_button: Button = %QuickBuyButton
@onready var _hint_label: Label = %HintLabel
@onready var _execute_button: Button = %ExecuteButton


func _ready() -> void:
	var rate: float = GameService.content.balance.get_float("tap.auto_tap_rate")
	_auto_tap = FixedStep.new(1.0 / maxf(rate, 1.0), 1.0)
	_colors = GameService.content.themes[ContentDB.DEFAULT_THEME]["colors"]
	_execute_button.button_down.connect(_on_execute_down)
	_execute_button.button_up.connect(_on_execute_up)
	_quick_buy_button.pressed.connect(_on_quick_buy)
	Events.console_line.connect(func(_entry: Dictionary) -> void: redraw_console())
	Events.state_replaced.connect(refresh)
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


## Rebuilds the console text from GameService.console.
func redraw_console() -> void:
	var lines: PackedStringArray = []
	for entry: Dictionary in GameService.console.entries():
		var color: Color = ThemeBuilder.color_for_kind(_colors, str(entry["kind"]))
		var text: String = UiFormat.console_line(entry).replace("[", "[lb]")
		lines.append("[color=#%s]> %s[/color]" % [color.to_html(false), text])
	_console.text = "\n".join(lines)


func _on_execute_down() -> void:
	_holding = true
	_held_s = 0.0
	_auto_tap.reset()
	GameService.tap()
	_session_taps += 1
	var seen: bool = Disclosure.hint_seen(GameService.state, HINT_HOLD)
	if not seen and _session_taps >= HINT_AFTER_TAPS:
		_hint_label.show()


func _on_execute_up() -> void:
	_holding = false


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
