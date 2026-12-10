class_name NavBar
extends HBoxContainer
## Bottom tab bar (brief 8.2). Tabs are added as they unlock; one is selected at a time.

signal tab_selected(tab: String)

## Touch target height in base-viewport pixels (brief: at least 44 pt).
const BUTTON_HEIGHT: int = 150

var _group: ButtonGroup = ButtonGroup.new()
var _buttons: Dictionary[String, Button] = {}
var _badges: Dictionary[String, int] = {}


## Shows a button for each tab in `tabs` (in order), keeping existing ones.
func set_tabs(tabs: PackedStringArray) -> void:
	for tab: String in tabs:
		if _buttons.has(tab):
			continue
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = _group
		button.theme_type_variation = ThemeBuilder.TAB_BUTTON
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
		button.pressed.connect(func() -> void: tab_selected.emit(tab))
		add_child(button)
		_buttons[tab] = button
	for i: int in tabs.size():
		move_child(_buttons[tabs[i]], i)
	_relabel()


## Marks `tab` as selected (without emitting tab_selected).
func select(tab: String) -> void:
	# set_pressed_no_signal does not release the group's other buttons, so a tab opened from
	# code (OPEN BLACK MARKET, the top bar) used to leave the previous one highlighted too.
	for key: String in _buttons:
		_buttons[key].set_pressed_no_signal(key == tab)


## Shows `count` next to the tab label (0 hides it).
func set_badge(tab: String, count: int) -> void:
	if _badges.get(tab, 0) == count:
		return
	_badges[tab] = count
	_relabel()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_relabel()


func _relabel() -> void:
	for tab: String in _buttons:
		var label: String = tr(GameService.tab_key(tab))
		var count: int = _badges.get(tab, 0)
		_buttons[tab].text = label if count <= 0 else "%s %d" % [label, count]
