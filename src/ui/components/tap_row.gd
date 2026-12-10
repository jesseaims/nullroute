class_name TapRow
extends PanelContainer
## A button-looking row for scrollable lists. Unlike Button it never captures the finger: every
## event passes on to the ScrollContainer, and `tapped` fires only for a press and release that
## moved less than TAP_SLOP. So a drag scrolls smoothly and never highlights or triggers rows.

signal tapped

## Finger movement (base-viewport px) that turns a press into a scroll.
const TAP_SLOP: float = 24.0

var _label: Label
var _armed: bool = false
var _press_at: Vector2 = Vector2.ZERO


func _init(text: String = "", danger: bool = false) -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	theme_type_variation = ThemeBuilder.LIST_ROW_DANGER if danger else ThemeBuilder.LIST_ROW
	custom_minimum_size = Vector2(0, UiBuild.TOUCH_HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label = Label.new()
	_label.text = text
	_label.theme_type_variation = ThemeBuilder.LIST_ROW_LABEL
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_label)


## Label text.
func set_text(text: String) -> void:
	_label.text = text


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
