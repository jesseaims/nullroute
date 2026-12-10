class_name MoreScreen
extends VBoxContainer
## MORE tab (brief 8.2): a menu of Stats, Badges, Black Market, Settings and Diagnostics. Each
## entry opens its pane, which has a back row to the menu; tapping MORE again also returns to it.
## The Black Market entry appears once Operations (and so Credits) are unlocked, or while a season
## runs (its shop is there). The menu replaced a row of five chips that did not fit the width.

signal import_requested
signal licenses_requested
signal toast_requested(text: String)

const REFRESH_INTERVAL_S: float = 0.5
const PANE_MENU: String = "menu"
const PANE_STATS: String = "stats"
const PANE_BADGES: String = "badges"
const PANE_MARKET: String = "market"
const PANE_SETTINGS: String = "settings"
const PANE_DIAGNOSTICS: String = "diagnostics"

var _panes: Dictionary[String, Control] = {}
## Menu rows by pane.
var _entries: Dictionary[String, TapRow] = {}
var _current: String = PANE_MENU
var _refresh_s: float = 0.0
var _menu: VBoxContainer
var _back: TapRow

@onready var _host: VBoxContainer = %PaneHost


func _ready() -> void:
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 14)
	_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host.add_child(_menu)
	_back = UiBuild.list_button(tr("UI_MORE_BACK"), show_menu)
	_back.set_style(TapRow.Style.GHOST)
	_host.add_child(_back)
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
	Events.state_replaced.connect(_update_entries)
	Events.season_changed.connect(func(_season_id: String) -> void: _update_entries())
	_update_entries()
	show_menu()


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
	_menu.visible = pane == PANE_MENU
	_back.visible = pane != PANE_MENU
	for key: String in _panes:
		_panes[key].visible = key == pane
	_refresh_current()


## Shows the menu.
func show_menu() -> void:
	show_pane(PANE_MENU)


## Pane on screen (PANE_MENU for the menu).
func current_pane() -> String:
	return _current


func _add_pane(pane: String, key: String, node: Control) -> void:
	var entry: TapRow = UiBuild.list_button("", show_pane.bind(pane))
	entry.set_label_value(tr(key), "")
	_menu.add_child(entry)
	_entries[pane] = entry
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host.add_child(node)
	_panes[pane] = node


func _update_entries() -> void:
	var market: bool = (
		Disclosure.is_unlocked(GameService.state, Disclosure.TAB_OPS)
		or not GameService.sim.season_id.is_empty()
	)
	_entries[PANE_MARKET].visible = market
	if not market and _current == PANE_MARKET:
		show_menu()


## Values shown on the right of the menu rows.
func _refresh_menu() -> void:
	var state: GameState = GameService.state
	var content: ContentDB = GameService.content
	var badges: Dictionary = {
		"owned": state.achievements.size(), "total": content.achievements.size()
	}
	_entries[PANE_BADGES].set_label_value(
		tr("UI_PANE_BADGES"), tr("UI_MORE_BADGES_VALUE").format(badges)
	)
	_entries[PANE_MARKET].set_label_value(
		tr("UI_PANE_MARKET"), tr("UI_MORE_CREDITS_VALUE").format({"credits": state.credits})
	)


func _refresh_current() -> void:
	if _current == PANE_MENU:
		_refresh_menu()
		return
	_panes[_current].call("refresh")


func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		_update_entries()
		_refresh_current()
