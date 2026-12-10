class_name ThemeBuilder
extends RefCounted
## Builds the game's Theme from a palette (data/themes.json) and the bundled fonts.
## All colors and styles live here: scenes pick a type variation instead of overriding colors.

const FONT_REGULAR: String = "res://assets/fonts/JetBrainsMono-Regular.ttf"
const FONT_BOLD: String = "res://assets/fonts/JetBrainsMono-Bold.ttf"

# Sizes in base-viewport pixels (1179 wide, about 3 px per iOS point).
const SIZE_BODY: int = 42
const SIZE_SMALL: int = 34
const SIZE_HEADER: int = 46
const SIZE_BIG: int = 112
const SIZE_EXECUTE: int = 76
const SIZE_GLYPH: int = 30
const BORDER: int = 3
const BORDER_STRONG: int = 5
const RADIUS: int = 10
const PAD_X: int = 28
const PAD_Y: int = 18
const BAR_HEIGHT: int = 14
const SCROLL_WIDTH: int = 8

# Type variations used by scenes (theme_type_variation).
const DIM_LABEL: String = "DimLabel"
const HEADER_LABEL: String = "HeaderLabel"
const BIG_LABEL: String = "BigLabel"
const ACCENT_LABEL: String = "AccentLabel"
const WARNING_LABEL: String = "WarningLabel"
const GLYPH_LABEL: String = "GlyphLabel"
const BACKDROP_PANEL: String = "BackdropPanel"
const HIGHLIGHT_PANEL: String = "HighlightPanel"
const TAB_BUTTON: String = "TabButton"
const CHIP_BUTTON: String = "ChipButton"
const EXECUTE_BUTTON: String = "ExecuteButton"
const DANGER_BUTTON: String = "DangerButton"
const EVENT_BUTTON: String = "EventButton"
const MODAL_BACKDROP: String = "ModalBackdrop"
const LIST_ROW: String = "ListRowPanel"
const LIST_ROW_DANGER: String = "ListRowDangerPanel"
const LIST_ROW_LABEL: String = "ListRowLabel"
const TREE_NODE: String = "TreeNodeLabel"
const TREE_NODE_SELECTED: String = "TreeNodeSelectedLabel"

## Font scale per Settings text size.
const TEXT_SCALES: Dictionary[String, float] = {"s": 0.85, "m": 1.0, "l": 1.2}
## High Contrast palette overrides (AAA contrast on pure black, brief 8.4).
const HIGH_CONTRAST: Dictionary[String, Color] = {
	"background": Color(0, 0, 0),
	"panel": Color(0, 0, 0),
	"border": Color(0.75, 0.75, 0.75),
	"text": Color(1, 1, 1),
	"dim": Color(0.82, 0.82, 0.82),
	"pressed": Color(0.22, 0.22, 0.22),
}

## Palette in use (set by main.gd; read by widgets that draw colors themselves).
static var current_colors: Dictionary = {}


## Palette adjusted for the accessibility settings.
static func palette(colors: Dictionary, high_contrast: bool) -> Dictionary:
	var result: Dictionary = colors.duplicate()
	if high_contrast:
		for key: String in HIGH_CONTRAST:
			result[key] = HIGH_CONTRAST[key]
	return result


## Theme for a palette {"background", "panel", "border", "text", "dim", "accent", "warning",
## "danger", "info"} (Colors). `text_scale` multiplies every font size.
static func build(colors: Dictionary, text_scale: float = 1.0) -> Theme:
	var theme := Theme.new()
	var regular: Font = load(FONT_REGULAR)
	var bold: Font = load(FONT_BOLD)
	theme.default_font = regular
	theme.default_font_size = _scaled(SIZE_BODY, text_scale)
	var danger: Color = colors["danger"]
	var background: Color = colors["background"]
	var panel: Color = colors["panel"]
	var border: Color = colors["border"]
	var text: Color = colors["text"]
	var dim: Color = colors["dim"]
	var accent: Color = colors["accent"]
	var warning: Color = colors["warning"]
	# Background of pressed buttons (a darker border tone unless the palette sets one).
	var pressed: Color = colors.get("pressed", border)

	theme.set_color("font_color", "Label", text)
	_label_variation(theme, DIM_LABEL, dim, _scaled(SIZE_SMALL, text_scale), null)
	_label_variation(theme, HEADER_LABEL, text, _scaled(SIZE_HEADER, text_scale), bold)
	_label_variation(theme, BIG_LABEL, accent, _scaled(SIZE_BIG, text_scale), bold)
	_label_variation(theme, ACCENT_LABEL, accent, _scaled(SIZE_BODY, text_scale), null)
	_label_variation(theme, WARNING_LABEL, warning, _scaled(SIZE_SMALL, text_scale), null)
	_label_variation(theme, GLYPH_LABEL, accent, _scaled(SIZE_GLYPH, text_scale), bold)
	_label_variation(theme, TREE_NODE, text, _scaled(SIZE_SMALL, text_scale), null)
	theme.set_stylebox("normal", TREE_NODE, _box(panel, border, BORDER))
	_label_variation(theme, TREE_NODE_SELECTED, accent, _scaled(SIZE_SMALL, text_scale), bold)
	theme.set_stylebox("normal", TREE_NODE_SELECTED, _box(panel, accent, BORDER_STRONG))

	theme.set_stylebox("panel", "PanelContainer", _box(panel, border, BORDER))
	theme.set_stylebox("panel", "Panel", _box(background, background, 0))
	theme.set_type_variation(BACKDROP_PANEL, "PanelContainer")
	theme.set_stylebox("panel", BACKDROP_PANEL, _box(background, background, 0))
	theme.set_type_variation(HIGHLIGHT_PANEL, "PanelContainer")
	theme.set_stylebox("panel", HIGHLIGHT_PANEL, _box(panel, accent, BORDER))

	_button(theme, "Button", panel, border, text, dim, accent, BORDER, pressed)
	theme.set_font("font", "Button", bold)
	theme.set_type_variation(CHIP_BUTTON, "Button")
	_button(theme, CHIP_BUTTON, background, border, dim, dim, accent, BORDER, pressed)
	theme.set_font_size("font_size", CHIP_BUTTON, _scaled(SIZE_SMALL, text_scale))
	theme.set_type_variation(EXECUTE_BUTTON, "Button")
	_button(theme, EXECUTE_BUTTON, panel, accent, accent, dim, background, BORDER_STRONG)
	theme.set_stylebox("pressed", EXECUTE_BUTTON, _box(accent, accent, BORDER_STRONG))
	theme.set_font_size("font_size", EXECUTE_BUTTON, _scaled(SIZE_EXECUTE, text_scale))
	theme.set_type_variation(DANGER_BUTTON, "Button")
	_button(theme, DANGER_BUTTON, panel, danger, danger, dim, accent, BORDER_STRONG)
	theme.set_type_variation(EVENT_BUTTON, "Button")
	_button(theme, EVENT_BUTTON, background, warning, warning, dim, accent, BORDER_STRONG)
	theme.set_font_size("font_size", EVENT_BUTTON, _scaled(SIZE_SMALL, text_scale))
	theme.set_type_variation(LIST_ROW, "PanelContainer")
	theme.set_stylebox("panel", LIST_ROW, _box(panel, border, BORDER))
	theme.set_type_variation(LIST_ROW_DANGER, "PanelContainer")
	theme.set_stylebox("panel", LIST_ROW_DANGER, _box(panel, danger, BORDER_STRONG))
	_label_variation(theme, LIST_ROW_LABEL, text, _scaled(SIZE_BODY, text_scale), bold)
	theme.set_type_variation(MODAL_BACKDROP, "PanelContainer")
	var backdrop: StyleBoxFlat = _box(Color(background, 0.85), Color(background, 0.85), 0)
	backdrop.set_corner_radius_all(0)
	theme.set_stylebox("panel", MODAL_BACKDROP, backdrop)
	theme.set_type_variation(TAB_BUTTON, "Button")
	_tab_button(theme, panel, border, dim, accent)
	theme.set_font_size("font_size", TAB_BUTTON, _scaled(SIZE_SMALL, text_scale))

	var bar_bg: StyleBoxFlat = _box(background, border, 2)
	bar_bg.content_margin_top = BAR_HEIGHT / 2.0
	bar_bg.content_margin_bottom = BAR_HEIGHT / 2.0
	theme.set_stylebox("background", "ProgressBar", bar_bg)
	theme.set_stylebox("fill", "ProgressBar", _box(accent, accent, 0))

	theme.set_color("default_color", "RichTextLabel", text)
	theme.set_font("normal_font", "RichTextLabel", regular)
	theme.set_font("bold_font", "RichTextLabel", bold)
	theme.set_font_size("normal_font_size", "RichTextLabel", _scaled(SIZE_SMALL, text_scale))
	theme.set_font_size("bold_font_size", "RichTextLabel", _scaled(SIZE_SMALL, text_scale))
	theme.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())
	for edit_type: String in ["TextEdit", "LineEdit"]:
		theme.set_stylebox("normal", edit_type, _box(background, border, BORDER))
		theme.set_stylebox("focus", edit_type, _box(background, accent, BORDER))
		theme.set_color("font_color", edit_type, text)
		theme.set_color("font_placeholder_color", edit_type, dim)
		theme.set_font_size("font_size", edit_type, _scaled(SIZE_SMALL, text_scale))

	var grabber: StyleBoxFlat = _box(dim, dim, 0)
	grabber.content_margin_left = SCROLL_WIDTH / 2.0
	grabber.content_margin_right = SCROLL_WIDTH / 2.0
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(state, "VScrollBar", grabber)
	theme.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	theme.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	return theme


## Accent color of a palette for rich text (console lines). White before any palette is set
## (a screen can draw before the root scene applies the theme).
static func color_for_kind(colors: Dictionary, kind: String) -> Color:
	var key: String = "text"
	match kind:
		ConsoleLog.KIND_SUCCESS:
			key = "accent"
		ConsoleLog.KIND_WARNING:
			key = "warning"
		ConsoleLog.KIND_STORY:
			key = "info"
	return colors.get(key, Color.WHITE)


static func _label_variation(
	theme: Theme, variation: String, color: Color, size: int, font: Font
) -> void:
	theme.set_type_variation(variation, "Label")
	theme.set_color("font_color", variation, color)
	theme.set_font_size("font_size", variation, size)
	if font != null:
		theme.set_font("font", variation, font)


static func _button(
	theme: Theme,
	type: String,
	bg: Color,
	border: Color,
	text: Color,
	dim: Color,
	accent: Color,
	width: int,
	pressed: Color = Color.TRANSPARENT
) -> void:
	var pressed_bg: Color = border if pressed.a <= 0.0 else pressed
	theme.set_stylebox("normal", type, _box(bg, border, width))
	theme.set_stylebox("hover", type, _box(bg, accent, width))
	theme.set_stylebox("pressed", type, _box(pressed_bg, accent, width))
	theme.set_stylebox("hover_pressed", type, _box(pressed_bg, accent, width))
	theme.set_stylebox("disabled", type, _box(bg, border, width))
	theme.set_stylebox("focus", type, StyleBoxEmpty.new())
	theme.set_color("font_color", type, text)
	theme.set_color("font_hover_color", type, text)
	theme.set_color("font_focus_color", type, text)
	theme.set_color("font_pressed_color", type, accent)
	theme.set_color("font_hover_pressed_color", type, accent)
	theme.set_color("font_disabled_color", type, dim)


static func _tab_button(
	theme: Theme, panel: Color, border: Color, dim: Color, accent: Color
) -> void:
	var normal: StyleBoxFlat = _box(panel, border, 0)
	normal.border_width_top = BORDER
	var active: StyleBoxFlat = _box(panel, accent, 0)
	active.border_width_top = BORDER_STRONG
	theme.set_stylebox("normal", TAB_BUTTON, normal)
	theme.set_stylebox("hover", TAB_BUTTON, normal)
	theme.set_stylebox("pressed", TAB_BUTTON, active)
	theme.set_stylebox("hover_pressed", TAB_BUTTON, active)
	theme.set_stylebox("focus", TAB_BUTTON, StyleBoxEmpty.new())
	theme.set_color("font_color", TAB_BUTTON, dim)
	theme.set_color("font_hover_color", TAB_BUTTON, dim)
	theme.set_color("font_pressed_color", TAB_BUTTON, accent)
	theme.set_color("font_hover_pressed_color", TAB_BUTTON, accent)
	theme.set_font_size("font_size", TAB_BUTTON, SIZE_SMALL)


static func _scaled(size: int, text_scale: float) -> int:
	return roundi(size * text_scale)


static func _box(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(RADIUS)
	box.content_margin_left = PAD_X
	box.content_margin_right = PAD_X
	box.content_margin_top = PAD_Y
	box.content_margin_bottom = PAD_Y
	return box
