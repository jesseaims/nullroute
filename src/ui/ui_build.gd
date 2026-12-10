class_name UiBuild
extends RefCounted
## Small factories for widgets built in code (dialogs, lists). Styling comes from the theme
## through type variations; nothing here sets colors.

## Minimum touch target height in base-viewport pixels (brief 8.1: 44 pt).
const TOUCH_HEIGHT: int = 132
## Alternate home-screen icons written by tools/gen_icons.gd (its ALT_DIR), and the main icon.
const APP_ICON_DIR: String = "res://assets/icons/alt"
const APP_ICON_DEFAULT: String = "res://assets/icons/icon.png"
## Buttons pass input on (MOUSE_FILTER_PASS) so a drag that starts on them still scrolls the
## surrounding ScrollContainer, as in the Rigs and Upgrades lists.


## A label with `variation` (ThemeBuilder constant or "" for the default), wrapping text.
static func label(text: String, variation: String = "", centered: bool = false) -> Label:
	var result := Label.new()
	result.text = text
	result.theme_type_variation = variation
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if centered:
		result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return result


## A full-width button calling `on_press`.
static func button(text: String, on_press: Callable, variation: String = "") -> Button:
	var result := Button.new()
	result.text = text
	result.theme_type_variation = variation
	result.custom_minimum_size = Vector2(0, TOUCH_HEIGHT)
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	result.mouse_filter = Control.MOUSE_FILTER_PASS
	result.pressed.connect(on_press)
	return result


## A button-looking row for scrollable lists (see TapRow): drags always scroll.
static func list_button(text: String, on_tap: Callable, danger: bool = false) -> TapRow:
	var result := TapRow.new(text, danger)
	result.tapped.connect(on_tap)
	return result


## A hold-to-confirm button calling `on_confirmed`.
static func hold_button(text: String, on_confirmed: Callable) -> HoldButton:
	var result := HoldButton.new()
	result.text = text
	result.theme_type_variation = ThemeBuilder.DANGER_BUTTON
	result.custom_minimum_size = Vector2(0, TOUCH_HEIGHT)
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.mouse_filter = Control.MOUSE_FILTER_PASS
	result.confirmed.connect(on_confirmed)
	return result


## A square, non-interactive preview of the home-screen icon `icon_id` ("" is the default).
static func app_icon_preview(icon_id: String, side: float) -> TextureRect:
	var path: String = APP_ICON_DEFAULT
	if not icon_id.is_empty():
		path = APP_ICON_DIR.path_join(icon_id + ".png")
	var result := TextureRect.new()
	result.texture = load(path) as Texture2D
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.custom_minimum_size = Vector2(side, side)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


## A horizontal row whose children share the width.
static func row(children: Array[Control]) -> HBoxContainer:
	var result := HBoxContainer.new()
	result.add_theme_constant_override("separation", 20)
	for child: Control in children:
		child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		result.add_child(child)
	return result


## Removes and frees every child of `node`.
static func clear(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()
