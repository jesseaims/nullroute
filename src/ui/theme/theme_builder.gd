class_name ThemeBuilder
extends RefCounted
## Builds the game's Theme from a palette (data/themes.json) and the bundled fonts.
## All colors and styles live here: scenes pick a type variation instead of overriding colors.

const FONT_REGULAR: String = "res://assets/fonts/JetBrainsMono-Regular.ttf"
const FONT_BOLD: String = "res://assets/fonts/JetBrainsMono-Bold.ttf"

# Sizes in base-viewport pixels (1179 wide, about 3 px per iOS point).
const SIZE_BODY: int = 42
const SIZE_SMALL: int = 36
const SIZE_CAPTION: int = 34
const SIZE_HEADER: int = 52
const SIZE_TITLE: int = 60
const SIZE_BIG: int = 132
const SIZE_EXECUTE: int = 92
const SIZE_GLYPH: int = 30
const BORDER: int = 3
const BORDER_STRONG: int = 5
const RADIUS: int = 36
const RADIUS_SMALL: int = 27
const PAD_X: int = 36
const PAD_Y: int = 24
const BAR_HEIGHT: int = 20
const SCROLL_WIDTH: int = 8
## Derived surfaces (UI rebrand, see DESIGN.md): mixed from the palette so every theme gets them
## without new fields. Sunken: wells (console, bars, segmented controls); raised: controls.
const SUNKEN_TOWARDS_BACKGROUND: float = 0.2
const RAISED_ACCENT: float = 0.09
const RAISED_HI_ACCENT: float = 0.16
const DANGER_TINT: float = 0.16
## Secondary text is the palette's dim mixed towards text, so it stays above 4.5:1 on controls.
const MUTED_TOWARDS_TEXT: float = 0.28

# Type variations used by scenes (theme_type_variation).
const DIM_LABEL: String = "DimLabel"
const CAPTION_LABEL: String = "CaptionLabel"
const HEADER_LABEL: String = "HeaderLabel"
const TITLE_LABEL: String = "TitleLabel"
const BIG_LABEL: String = "BigLabel"
const ACCENT_LABEL: String = "AccentLabel"
const STRONG_LABEL: String = "StrongLabel"
const WARNING_LABEL: String = "WarningLabel"
const INFO_LABEL: String = "InfoLabel"
const GLYPH_LABEL: String = "GlyphLabel"
const TAG_LABEL: String = "TagLabel"
const BACKDROP_PANEL: String = "BackdropPanel"
const HIGHLIGHT_PANEL: String = "HighlightPanel"
const SUNKEN_PANEL: String = "SunkenPanel"
const TAB_BAR_PANEL: String = "TabBarPanel"
const TAB_BUTTON: String = "TabButton"
const CHIP_BUTTON: String = "ChipButton"
const PRIMARY_BUTTON: String = "PrimaryButton"
const EXECUTE_BUTTON: String = "ExecuteButton"
const DANGER_BUTTON: String = "DangerButton"
const EVENT_BUTTON: String = "EventButton"
const MODAL_BACKDROP: String = "ModalBackdrop"
const LIST_ROW: String = "ListRowPanel"
const LIST_ROW_PRIMARY: String = "ListRowPrimaryPanel"
const LIST_ROW_GHOST: String = "ListRowGhostPanel"
const LIST_ROW_OFF: String = "ListRowOffPanel"
const LIST_ROW_DANGER: String = "ListRowDangerPanel"
const LIST_ROW_SELECTED: String = "ListRowSelectedPanel"
const LIST_ROW_SELECTED_LABEL: String = "ListRowSelectedLabel"
const LIST_ROW_LABEL: String = "ListRowLabel"
const LIST_ROW_PRIMARY_LABEL: String = "ListRowPrimaryLabel"
const LIST_ROW_OFF_LABEL: String = "ListRowOffLabel"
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


## Surfaces derived from a palette: "sunken", "raised", "raised_hi", "muted", "danger_tint".
static func derived(colors: Dictionary) -> Dictionary:
	var background: Color = colors["background"]
	var panel: Color = colors["panel"]
	var accent: Color = colors["accent"]
	return {
		"sunken": panel.lerp(background, SUNKEN_TOWARDS_BACKGROUND),
		"raised": panel.lerp(accent, RAISED_ACCENT),
		"raised_hi": panel.lerp(accent, RAISED_HI_ACCENT),
		"muted": (colors["dim"] as Color).lerp(colors["text"], MUTED_TOWARDS_TEXT),
		"danger_tint": panel.lerp(colors["danger"], DANGER_TINT),
	}


## Theme for a palette {"background", "panel", "border", "text", "dim", "accent", "warning",
## "danger", "info"} (Colors). `text_scale` multiplies every font size.
## Hierarchy comes from surfaces, not borders: panels have no border, controls a tinted fill,
## the one action to take a full accent fill; borders mark selection, "best" and danger only.
static func build(colors: Dictionary, text_scale: float = 1.0) -> Theme:
	var theme := Theme.new()
	var regular: Font = load(FONT_REGULAR)
	var bold: Font = load(FONT_BOLD)
	theme.default_font = regular
	theme.default_font_size = _scaled(SIZE_BODY, text_scale)
	var mix: Dictionary = derived(colors)
	var danger: Color = colors["danger"]
	var background: Color = colors["background"]
	var panel: Color = colors["panel"]
	var border: Color = colors["border"]
	var text: Color = colors["text"]
	var dim: Color = colors["dim"]
	var accent: Color = colors["accent"]
	var warning: Color = colors["warning"]
	var sunken: Color = mix["sunken"]
	var raised: Color = mix["raised"]
	var raised_hi: Color = mix["raised_hi"]
	var muted: Color = mix["muted"]
	# High Contrast sets "pressed"; otherwise a pressed control drops to the plain raised tone.
	var pressed: Color = colors.get("pressed", raised)

	theme.set_color("font_color", "Label", text)
	_label_variation(theme, DIM_LABEL, muted, _scaled(SIZE_SMALL, text_scale), null)
	_label_variation(theme, CAPTION_LABEL, muted, _scaled(SIZE_CAPTION, text_scale), null)
	_label_variation(theme, HEADER_LABEL, text, _scaled(SIZE_HEADER, text_scale), bold)
	_label_variation(theme, TITLE_LABEL, text, _scaled(SIZE_TITLE, text_scale), bold)
	_label_variation(theme, BIG_LABEL, accent, _scaled(SIZE_BIG, text_scale), bold)
	_label_variation(theme, ACCENT_LABEL, accent, _scaled(SIZE_BODY, text_scale), bold)
	_label_variation(theme, STRONG_LABEL, text, _scaled(SIZE_BODY, text_scale), bold)
	_label_variation(theme, WARNING_LABEL, warning, _scaled(SIZE_SMALL, text_scale), bold)
	_label_variation(theme, INFO_LABEL, colors["info"], _scaled(SIZE_SMALL, text_scale), bold)
	_label_variation(theme, GLYPH_LABEL, accent, _scaled(SIZE_GLYPH, text_scale), bold)
	_label_variation(theme, TAG_LABEL, background, _scaled(SIZE_CAPTION, text_scale), bold)
	var tag: StyleBoxFlat = _box(accent, accent, 0, RADIUS_SMALL / 2)
	tag.content_margin_left = 14
	tag.content_margin_right = 14
	tag.content_margin_top = 4
	tag.content_margin_bottom = 4
	theme.set_stylebox("normal", TAG_LABEL, tag)
	_label_variation(theme, TREE_NODE, text, _scaled(SIZE_SMALL, text_scale), null)
	theme.set_stylebox("normal", TREE_NODE, _box(raised_hi, raised_hi, 0, RADIUS_SMALL))
	_label_variation(theme, TREE_NODE_SELECTED, accent, _scaled(SIZE_SMALL, text_scale), bold)
	theme.set_stylebox(
		"normal", TREE_NODE_SELECTED, _box(raised, accent, BORDER_STRONG, RADIUS_SMALL)
	)

	theme.set_stylebox("panel", "PanelContainer", _box(panel, panel, 0))
	theme.set_stylebox("panel", "Panel", _box(background, background, 0))
	theme.set_type_variation(BACKDROP_PANEL, "PanelContainer")
	theme.set_stylebox("panel", BACKDROP_PANEL, _box(background, background, 0))
	theme.set_type_variation(HIGHLIGHT_PANEL, "PanelContainer")
	theme.set_stylebox("panel", HIGHLIGHT_PANEL, _box(panel, accent, BORDER))
	theme.set_type_variation(SUNKEN_PANEL, "PanelContainer")
	theme.set_stylebox("panel", SUNKEN_PANEL, _box(sunken, sunken, 0))
	theme.set_type_variation(TAB_BAR_PANEL, "PanelContainer")
	var tab_bar: StyleBoxFlat = _box(panel.lerp(background, 0.3), border, 0, 0)
	tab_bar.border_width_top = BORDER
	tab_bar.content_margin_left = 18
	tab_bar.content_margin_right = 18
	tab_bar.content_margin_top = 14
	tab_bar.content_margin_bottom = 14
	theme.set_stylebox("panel", TAB_BAR_PANEL, tab_bar)

	_button(theme, "Button", raised_hi, text, muted, accent, pressed, sunken)
	theme.set_font("font", "Button", bold)
	theme.set_type_variation(PRIMARY_BUTTON, "Button")
	_button(
		theme, PRIMARY_BUTTON, accent, background, muted, background, accent.darkened(0.25), sunken
	)
	theme.set_type_variation(CHIP_BUTTON, "Button")
	_button(theme, CHIP_BUTTON, sunken, muted, dim, accent, raised_hi, sunken)
	theme.set_stylebox("pressed", CHIP_BUTTON, _box(raised_hi, raised_hi, 0, RADIUS_SMALL))
	theme.set_stylebox("hover_pressed", CHIP_BUTTON, _box(raised_hi, raised_hi, 0, RADIUS_SMALL))
	theme.set_font_size("font_size", CHIP_BUTTON, _scaled(SIZE_SMALL, text_scale))
	theme.set_type_variation(EXECUTE_BUTTON, "Button")
	_button(theme, EXECUTE_BUTTON, raised, accent, dim, accent, raised_hi, sunken)
	for state: String in ["normal", "hover", "disabled"]:
		theme.set_stylebox(state, EXECUTE_BUTTON, _box(raised, accent, BORDER_STRONG, RADIUS * 2))
	for state: String in ["pressed", "hover_pressed"]:
		theme.set_stylebox(
			state, EXECUTE_BUTTON, _box(raised_hi, accent, BORDER_STRONG, RADIUS * 2)
		)
	theme.set_font_size("font_size", EXECUTE_BUTTON, _scaled(SIZE_EXECUTE, text_scale))
	theme.set_type_variation(DANGER_BUTTON, "Button")
	_button(theme, DANGER_BUTTON, mix["danger_tint"], danger, dim, danger, pressed, sunken)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		theme.set_stylebox(state, DANGER_BUTTON, _box(mix["danger_tint"], danger, BORDER))
	theme.set_type_variation(EVENT_BUTTON, "Button")
	_button(theme, EVENT_BUTTON, background, warning, dim, warning, raised, sunken)
	for state: String in ["normal", "hover"]:
		theme.set_stylebox(state, EVENT_BUTTON, _box(background, warning, BORDER_STRONG))
	theme.set_font_size("font_size", EVENT_BUTTON, _scaled(SIZE_SMALL, text_scale))

	theme.set_type_variation(LIST_ROW, "PanelContainer")
	theme.set_stylebox("panel", LIST_ROW, _box(raised_hi, raised_hi, 0))
	theme.set_type_variation(LIST_ROW_PRIMARY, "PanelContainer")
	theme.set_stylebox("panel", LIST_ROW_PRIMARY, _box(accent, accent, 0))
	theme.set_type_variation(LIST_ROW_GHOST, "PanelContainer")
	theme.set_stylebox("panel", LIST_ROW_GHOST, _box(Color(panel, 0.0), border, BORDER))
	theme.set_type_variation(LIST_ROW_OFF, "PanelContainer")
	theme.set_stylebox("panel", LIST_ROW_OFF, _box(sunken, sunken, 0))
	theme.set_type_variation(LIST_ROW_SELECTED, "PanelContainer")
	theme.set_stylebox("panel", LIST_ROW_SELECTED, _box(raised, accent, BORDER))
	_label_variation(theme, LIST_ROW_SELECTED_LABEL, accent, _scaled(SIZE_BODY, text_scale), bold)
	theme.set_type_variation(LIST_ROW_DANGER, "PanelContainer")
	theme.set_stylebox("panel", LIST_ROW_DANGER, _box(mix["danger_tint"], danger, BORDER))
	_label_variation(theme, LIST_ROW_LABEL, text, _scaled(SIZE_BODY, text_scale), bold)
	_label_variation(
		theme, LIST_ROW_PRIMARY_LABEL, background, _scaled(SIZE_BODY, text_scale), bold
	)
	_label_variation(theme, LIST_ROW_OFF_LABEL, dim, _scaled(SIZE_BODY, text_scale), bold)
	theme.set_type_variation(MODAL_BACKDROP, "PanelContainer")
	var backdrop: StyleBoxFlat = _box(Color(background, 0.85), Color(background, 0.85), 0)
	backdrop.set_corner_radius_all(0)
	theme.set_stylebox("panel", MODAL_BACKDROP, backdrop)
	theme.set_type_variation(TAB_BUTTON, "Button")
	_tab_button(theme, raised, dim, accent)
	theme.set_font_size("font_size", TAB_BUTTON, _scaled(SIZE_CAPTION, text_scale))

	var bar_bg: StyleBoxFlat = _box(sunken, border, 2, BAR_HEIGHT / 2)
	bar_bg.content_margin_top = BAR_HEIGHT / 2.0
	bar_bg.content_margin_bottom = BAR_HEIGHT / 2.0
	theme.set_stylebox("background", "ProgressBar", bar_bg)
	theme.set_stylebox("fill", "ProgressBar", _box(accent, accent, 0, BAR_HEIGHT / 2))

	theme.set_color("default_color", "RichTextLabel", text)
	theme.set_font("normal_font", "RichTextLabel", regular)
	theme.set_font("bold_font", "RichTextLabel", bold)
	theme.set_font_size("normal_font_size", "RichTextLabel", _scaled(SIZE_SMALL, text_scale))
	theme.set_font_size("bold_font_size", "RichTextLabel", _scaled(SIZE_SMALL, text_scale))
	theme.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())
	for edit_type: String in ["TextEdit", "LineEdit"]:
		theme.set_stylebox("normal", edit_type, _box(sunken, border, BORDER))
		theme.set_stylebox("focus", edit_type, _box(sunken, accent, BORDER))
		theme.set_color("font_color", edit_type, text)
		theme.set_color("font_placeholder_color", edit_type, muted)
		theme.set_font_size("font_size", edit_type, _scaled(SIZE_SMALL, text_scale))

	var grabber: StyleBoxFlat = _box(dim, dim, 0, SCROLL_WIDTH / 2)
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


## Filled button without a border: `pressed` is the pressed fill, `off` the disabled fill.
static func _button(
	theme: Theme,
	type: String,
	bg: Color,
	text: Color,
	dim: Color,
	pressed_text: Color,
	pressed: Color,
	off: Color
) -> void:
	theme.set_stylebox("normal", type, _box(bg, bg, 0))
	theme.set_stylebox("hover", type, _box(bg, bg, 0))
	theme.set_stylebox("pressed", type, _box(pressed, pressed, 0))
	theme.set_stylebox("hover_pressed", type, _box(pressed, pressed, 0))
	theme.set_stylebox("disabled", type, _box(off, off, 0))
	theme.set_stylebox("focus", type, StyleBoxEmpty.new())
	theme.set_color("font_color", type, text)
	theme.set_color("font_hover_color", type, text)
	theme.set_color("font_focus_color", type, text)
	theme.set_color("font_pressed_color", type, pressed_text)
	theme.set_color("font_hover_pressed_color", type, pressed_text)
	theme.set_color("font_disabled_color", type, dim)


## Tab bar buttons: the selected tab gets a raised fill and the accent color.
static func _tab_button(theme: Theme, raised: Color, dim: Color, accent: Color) -> void:
	var normal: StyleBoxFlat = _box(Color(raised, 0.0), Color(raised, 0.0), 0, RADIUS_SMALL)
	var active: StyleBoxFlat = _box(raised, raised, 0, RADIUS_SMALL)
	for box: StyleBoxFlat in [normal, active]:
		box.content_margin_left = 6
		box.content_margin_right = 6
	theme.set_stylebox("normal", TAB_BUTTON, normal)
	theme.set_stylebox("hover", TAB_BUTTON, normal)
	theme.set_stylebox("pressed", TAB_BUTTON, active)
	theme.set_stylebox("hover_pressed", TAB_BUTTON, active)
	theme.set_stylebox("focus", TAB_BUTTON, StyleBoxEmpty.new())
	theme.set_color("font_color", TAB_BUTTON, dim)
	theme.set_color("font_hover_color", TAB_BUTTON, dim)
	theme.set_color("font_pressed_color", TAB_BUTTON, accent)
	theme.set_color("font_hover_pressed_color", TAB_BUTTON, accent)


static func _scaled(size: int, text_scale: float) -> int:
	return roundi(size * text_scale)


static func _box(bg: Color, border: Color, width: int, radius: int = RADIUS) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	box.content_margin_left = PAD_X
	box.content_margin_right = PAD_X
	box.content_margin_top = PAD_Y
	box.content_margin_bottom = PAD_Y
	return box
