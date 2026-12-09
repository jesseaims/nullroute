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


## Theme for a palette {"background", "panel", "border", "text", "dim", "accent", "warning",
## "danger", "info"} (Colors).
static func build(colors: Dictionary) -> Theme:
	var theme := Theme.new()
	var regular: Font = load(FONT_REGULAR)
	var bold: Font = load(FONT_BOLD)
	theme.default_font = regular
	theme.default_font_size = SIZE_BODY
	var background: Color = colors["background"]
	var panel: Color = colors["panel"]
	var border: Color = colors["border"]
	var text: Color = colors["text"]
	var dim: Color = colors["dim"]
	var accent: Color = colors["accent"]
	var warning: Color = colors["warning"]

	theme.set_color("font_color", "Label", text)
	_label_variation(theme, DIM_LABEL, dim, SIZE_SMALL, null)
	_label_variation(theme, HEADER_LABEL, text, SIZE_HEADER, bold)
	_label_variation(theme, BIG_LABEL, accent, SIZE_BIG, bold)
	_label_variation(theme, ACCENT_LABEL, accent, SIZE_BODY, null)
	_label_variation(theme, WARNING_LABEL, warning, SIZE_SMALL, null)
	_label_variation(theme, GLYPH_LABEL, accent, SIZE_GLYPH, bold)

	theme.set_stylebox("panel", "PanelContainer", _box(panel, border, BORDER))
	theme.set_stylebox("panel", "Panel", _box(background, background, 0))
	theme.set_type_variation(BACKDROP_PANEL, "PanelContainer")
	theme.set_stylebox("panel", BACKDROP_PANEL, _box(background, background, 0))
	theme.set_type_variation(HIGHLIGHT_PANEL, "PanelContainer")
	theme.set_stylebox("panel", HIGHLIGHT_PANEL, _box(panel, accent, BORDER))

	_button(theme, "Button", panel, border, text, dim, accent, BORDER)
	theme.set_font("font", "Button", bold)
	theme.set_type_variation(CHIP_BUTTON, "Button")
	_button(theme, CHIP_BUTTON, background, border, dim, dim, accent, BORDER)
	theme.set_font_size("font_size", CHIP_BUTTON, SIZE_SMALL)
	theme.set_type_variation(EXECUTE_BUTTON, "Button")
	_button(theme, EXECUTE_BUTTON, panel, accent, accent, dim, background, BORDER_STRONG)
	theme.set_stylebox("pressed", EXECUTE_BUTTON, _box(accent, accent, BORDER_STRONG))
	theme.set_font_size("font_size", EXECUTE_BUTTON, SIZE_EXECUTE)
	theme.set_type_variation(TAB_BUTTON, "Button")
	_tab_button(theme, panel, border, dim, accent)

	var bar_bg: StyleBoxFlat = _box(background, border, 2)
	bar_bg.content_margin_top = BAR_HEIGHT / 2.0
	bar_bg.content_margin_bottom = BAR_HEIGHT / 2.0
	theme.set_stylebox("background", "ProgressBar", bar_bg)
	theme.set_stylebox("fill", "ProgressBar", _box(accent, accent, 0))

	theme.set_color("default_color", "RichTextLabel", text)
	theme.set_font("normal_font", "RichTextLabel", regular)
	theme.set_font("bold_font", "RichTextLabel", bold)
	theme.set_font_size("normal_font_size", "RichTextLabel", SIZE_SMALL)
	theme.set_font_size("bold_font_size", "RichTextLabel", SIZE_SMALL)
	theme.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())

	var grabber: StyleBoxFlat = _box(dim, dim, 0)
	grabber.content_margin_left = SCROLL_WIDTH / 2.0
	grabber.content_margin_right = SCROLL_WIDTH / 2.0
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(state, "VScrollBar", grabber)
	theme.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	theme.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	return theme


## Accent color of a palette for rich text (console lines).
static func color_for_kind(colors: Dictionary, kind: String) -> Color:
	match kind:
		ConsoleLog.KIND_SUCCESS:
			return colors["accent"]
		ConsoleLog.KIND_WARNING:
			return colors["warning"]
	return colors["text"]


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
	width: int
) -> void:
	theme.set_stylebox("normal", type, _box(bg, border, width))
	theme.set_stylebox("hover", type, _box(bg, accent, width))
	theme.set_stylebox("pressed", type, _box(border, accent, width))
	theme.set_stylebox("hover_pressed", type, _box(border, accent, width))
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
