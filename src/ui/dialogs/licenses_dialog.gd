class_name LicensesDialog
extends ModalBase
## Settings > Open-source licenses: the game's own license, Godot's license, the font and every
## third-party component compiled into the engine, with the full license texts. The text is
## built when the dialog opens and freed when it closes.

## Height of the scrolling text area in base-viewport pixels.
const SCROLL_HEIGHT: int = 1500
## Gap between notice blocks.
const BLOCK_SPACING: int = 24

var _scroll: ScrollContainer
var _body: VBoxContainer


func _ready() -> void:
	content.add_child(UiBuild.label(tr("UI_LICENSES_TITLE"), ThemeBuilder.HEADER_LABEL, true))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(0, SCROLL_HEIGHT)
	content.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", BLOCK_SPACING)
	_scroll.add_child(_body)
	content.add_child(UiBuild.button(tr("UI_CLOSE"), close))


## Builds the notices and shows the dialog.
func open() -> void:
	_build()
	_scroll.scroll_vertical = 0
	super.open()


## Hides the dialog and frees the notices.
func close() -> void:
	super.close()
	UiBuild.clear(_body)


## Number of text blocks currently built (0 while closed).
func block_count() -> int:
	return _body.get_child_count()


func _build() -> void:
	UiBuild.clear(_body)
	var repo: String = SettingsPane.REPO_URL
	_header("NULLROUTE")
	_text(tr("UI_LICENSES_GAME").format({"url": repo}))
	_header("Godot Engine")
	_text(LicenseNotices.reflow(Engine.get_license_text()))
	_header(tr("UI_LICENSES_COMPONENTS"))
	_text(LicenseNotices.font_block())
	for block: String in LicenseNotices.component_blocks(Engine.get_copyright_info()):
		_text(block)
	_header(tr("UI_LICENSES_TEXTS"))
	for entry: Dictionary in LicenseNotices.license_texts(Engine.get_license_info()):
		_body.add_child(UiBuild.label(str(entry["name"]), ThemeBuilder.ACCENT_LABEL))
		_text(str(entry["text"]))


func _header(text: String) -> void:
	_body.add_child(UiBuild.label(text, ThemeBuilder.HEADER_LABEL))


func _text(text: String) -> void:
	_body.add_child(UiBuild.label(text, ThemeBuilder.DIM_LABEL))
