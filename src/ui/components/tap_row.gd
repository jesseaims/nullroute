class_name TapRow
extends PanelContainer
## A button-looking row for scrollable lists. Unlike Button it never captures the finger: every
## event passes on to the ScrollContainer, and `tapped` fires only for a press and release that
## moved less than TAP_SLOP. So a drag scrolls smoothly and never highlights or triggers rows.

signal tapped

## Look of the row (UI rebrand): one PRIMARY action per screen region, TINT for the rest, GHOST
## for a side action, OFF when it cannot be done now, DANGER for destructive actions.
## SELECTED marks the chosen option of a picker.
enum Style { TINT, PRIMARY, GHOST, OFF, DANGER, SELECTED }

const PANELS: Dictionary[Style, String] = {
	Style.TINT: ThemeBuilder.LIST_ROW,
	Style.PRIMARY: ThemeBuilder.LIST_ROW_PRIMARY,
	Style.GHOST: ThemeBuilder.LIST_ROW_GHOST,
	Style.OFF: ThemeBuilder.LIST_ROW_OFF,
	Style.DANGER: ThemeBuilder.LIST_ROW_DANGER,
	Style.SELECTED: ThemeBuilder.LIST_ROW_SELECTED,
}
const LABELS: Dictionary[Style, String] = {
	Style.TINT: ThemeBuilder.LIST_ROW_LABEL,
	Style.PRIMARY: ThemeBuilder.LIST_ROW_PRIMARY_LABEL,
	Style.GHOST: ThemeBuilder.LIST_ROW_LABEL,
	Style.OFF: ThemeBuilder.LIST_ROW_OFF_LABEL,
	Style.DANGER: ThemeBuilder.LIST_ROW_LABEL,
	Style.SELECTED: ThemeBuilder.LIST_ROW_SELECTED_LABEL,
}

## Finger movement (base-viewport px) that turns a press into a scroll.
const TAP_SLOP: float = 24.0

var _label: Label
var _value: Label
var _style: Style = Style.TINT
var _armed: bool = false
var _press_at: Vector2 = Vector2.ZERO


func _init(text: String = "", danger: bool = false) -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(0, UiBuild.TOUCH_HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 24)
	add_child(line)
	_label = Label.new()
	_label.text = text
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_label)
	_value = Label.new()
	_value.theme_type_variation = ThemeBuilder.DIM_LABEL
	_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_value.visible = false
	line.add_child(_value)
	set_style(Style.DANGER if danger else Style.TINT)


## Label text.
func set_text(text: String) -> void:
	_label.text = text


## Label text.
func get_text() -> String:
	return _label.text


## Settings-style row: `label` on the left, `value` on the right in secondary color (accent
## color with `lit`, e.g. a switch that is on).
func set_label_value(label: String, value: String, lit: bool = false) -> void:
	_label.text = label
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_value.text = value
	_value.visible = not value.is_empty()
	_value.theme_type_variation = ThemeBuilder.ACCENT_LABEL if lit else ThemeBuilder.DIM_LABEL


## Changes the look (see Style).
func set_style(style: Style) -> void:
	_style = style
	theme_type_variation = PANELS[style]
	_label.theme_type_variation = LABELS[style]


## Current look.
func get_style() -> Style:
	return _style


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_armed = true
			_press_at = button.global_position
			_set_pressed_look(true)
		else:
			var was_tap: bool = _armed
			_disarm()
			if was_tap and get_global_rect().has_point(button.global_position):
				Audio.play_ui()
				tapped.emit()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _armed and motion.global_position.distance_to(_press_at) > TAP_SLOP:
		_disarm()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT or what == NOTIFICATION_VISIBILITY_CHANGED:
		_disarm()


func _disarm() -> void:
	_armed = false
	_set_pressed_look(false)


func _set_pressed_look(on: bool) -> void:
	self_modulate = Color(1, 1, 1, 0.6) if on else Color.WHITE
