class_name MoreScreen
extends VBoxContainer
## MORE tab (brief 8.2): Stats, Badges, Black Market, Settings and Diagnostics behind a row of
## chips. The Black Market chip appears once Operations (and so Credits) are unlocked, or while a
## season runs (its shop is there).

signal import_requested
signal licenses_requested
signal toast_requested(text: String)

const REFRESH_INTERVAL_S: float = 0.5
const PANE_STATS: String = "stats"
const PANE_BADGES: String = "badges"
const PANE_MARKET: String = "market"
const PANE_SETTINGS: String = "settings"
const PANE_DIAGNOSTICS: String = "diagnostics"

var _panes: Dictionary[String, Control] = {}
var _chips: Dictionary[String, Button] = {}
var _current: String = PANE_STATS
var _refresh_s: float = 0.0
var _group: ButtonGroup = ButtonGroup.new()

@onready var _chip_row: HBoxContainer = %Chips
@onready var _host: VBoxContainer = %PaneHost


func _ready() -> void:
	var settings := SettingsPane.new()
	settings.import_requested.connect(func() -> void: import_requested.emit())
	settings.licenses_requested.connect(func() -> void: licenses_requested.emit())
	settings.toast_requested.connect(func(text: String) -> void: toast_requested.emit(text))
	var diagnostics := DiagnosticsPane.new()
	diagnostics.toast_requested.connect(func(text: String) -> void: toast_requested.emit(text))
	_add_pane(PANE_STATS, "UI_PANE_STATS", StatsPane.new())
	_add_pane(PANE_BADGES, "UI_PANE_BADGES", BadgesPane.new())
	var market := MarketPane.new()
	market.toast_requested.connect(func(text: String) -> void: toast_requested.emit(text))
	_add_pane(PANE_MARKET, "UI_PANE_MARKET", market)
	_add_pane(PANE_SETTINGS, "UI_PANE_SETTINGS", settings)
	_add_pane(PANE_DIAGNOSTICS, "UI_PANE_DIAGNOSTICS", diagnostics)
	visibility_changed.connect(_on_visibility_changed)
	Events.state_replaced.connect(_update_chips)
	Events.season_changed.connect(func(_season_id: String) -> void: _update_chips())
	_update_chips()
	show_pane(PANE_STATS)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_refresh_s += delta
	# Settings rebuild on change only; the others are live.
	if _refresh_s >= REFRESH_INTERVAL_S and _current != PANE_SETTINGS:
		_refresh_s = 0.0
		_refresh_current()


## Shows one pane.
func show_pane(pane: String) -> void:
	_current = pane
	for key: String in _panes:
		_panes[key].visible = key == pane
	_chips[pane].set_pressed_no_signal(true)
	_refresh_current()


func _add_pane(pane: String, key: String, node: Control) -> void:
	var chip := Button.new()
	chip.toggle_mode = true
	chip.button_group = _group
	chip.text = key
	chip.theme_type_variation = ThemeBuilder.CHIP_BUTTON
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chip.custom_minimum_size = Vector2(0, UiBuild.TOUCH_HEIGHT)
	chip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	chip.pressed.connect(show_pane.bind(pane))
	_chip_row.add_child(chip)
	_chips[pane] = chip
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host.add_child(node)
	_panes[pane] = node


func _update_chips() -> void:
	var market: bool = (
		Disclosure.is_unlocked(GameService.state, Disclosure.TAB_OPS)
		or not GameService.sim.season_id.is_empty()
	)
	_chips[PANE_MARKET].visible = market
	if not market and _current == PANE_MARKET:
		show_pane(PANE_STATS)


func _refresh_current() -> void:
	_panes[_current].call("refresh")


func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		_update_chips()
		_refresh_current()
