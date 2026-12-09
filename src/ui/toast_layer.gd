class_name ToastLayer
extends Control
## Short non-blocking notifications stacked near the top (brief: never interrupt tapping).

const MAX_TOASTS: int = 3
const FADE_IN_S: float = 0.15
const SHOW_S: float = 2.8
const FADE_OUT_S: float = 0.4

@onready var _stack: VBoxContainer = %Stack


## Shows `text`; `variation` is a ThemeBuilder label variation.
func show_toast(text: String, variation: String = ThemeBuilder.ACCENT_LABEL) -> void:
	while _stack.get_child_count() >= MAX_TOASTS:
		var oldest: Node = _stack.get_child(0)
		_stack.remove_child(oldest)
		oldest.queue_free()
	var panel := PanelContainer.new()
	panel.theme_type_variation = ThemeBuilder.HIGHLIGHT_PANEL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)
	_stack.add_child(panel)
	panel.modulate.a = 0.0
	var tween: Tween = panel.create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, FADE_IN_S)
	tween.tween_interval(SHOW_S)
	tween.tween_property(panel, "modulate:a", 0.0, FADE_OUT_S)
	tween.tween_callback(panel.queue_free)
