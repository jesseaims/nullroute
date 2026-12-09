class_name SafeAreaContainer
extends MarginContainer
## Keeps its children inside the display's safe area on mobile (Dynamic Island, home indicator),
## plus a base padding. On desktop only the padding applies.

## Padding added on every side, in base-viewport pixels.
@export var base_padding: int = 24


func _ready() -> void:
	get_viewport().size_changed.connect(_update_margins)
	_update_margins()


func _update_margins() -> void:
	var insets: Vector4 = Vector4.ZERO  # left, top, right, bottom
	if OS.has_feature("mobile"):
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var window: Vector2i = DisplayServer.window_get_size()
		var visible: Vector2 = get_viewport().get_visible_rect().size
		if window.x > 0 and window.y > 0 and safe.size.x > 0 and safe.size.y > 0:
			var scale: Vector2 = visible / Vector2(window)
			insets = Vector4(
				safe.position.x * scale.x,
				safe.position.y * scale.y,
				(window.x - safe.end.x) * scale.x,
				(window.y - safe.end.y) * scale.y
			)
	add_theme_constant_override("margin_left", base_padding + roundi(insets.x))
	add_theme_constant_override("margin_top", base_padding + roundi(insets.y))
	add_theme_constant_override("margin_right", base_padding + roundi(insets.z))
	add_theme_constant_override("margin_bottom", base_padding + roundi(insets.w))
