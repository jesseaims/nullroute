class_name ImportDialog
extends ModalBase
## Import a save (brief 7.3): paste a string or read the export file, preview it, confirm.
## The current save is backed up before it is replaced.

var _input: TextEdit
var _preview: Label
var _confirm: Button
var _result: Dictionary = {}


func _ready() -> void:
	content.add_child(UiBuild.label(tr("UI_IMPORT_TITLE"), ThemeBuilder.HEADER_LABEL, true))
	_input = TextEdit.new()
	_input.placeholder_text = tr("UI_IMPORT_PLACEHOLDER")
	_input.custom_minimum_size = Vector2(0, 300)
	_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	content.add_child(_input)
	var paste: Button = UiBuild.button(tr("UI_PASTE"), _on_paste)
	var from_file: Button = UiBuild.button(tr("UI_FROM_FILE"), _on_from_file)
	content.add_child(UiBuild.row([paste, from_file] as Array[Control]))
	content.add_child(UiBuild.button(tr("UI_PREVIEW"), _on_preview))
	_preview = UiBuild.label("", ThemeBuilder.DIM_LABEL)
	content.add_child(_preview)
	_confirm = UiBuild.button(tr("UI_IMPORT_CONFIRM"), _on_confirm, ThemeBuilder.DANGER_BUTTON)
	_confirm.disabled = true
	content.add_child(_confirm)
	content.add_child(UiBuild.button(tr("UI_CANCEL"), close))


## Clears the previous attempt and opens the dialog.
func start() -> void:
	_input.text = ""
	_preview.text = ""
	_result = {}
	_confirm.disabled = true
	open()


func _on_paste() -> void:
	_input.text = DisplayServer.clipboard_get()
	_on_preview()


func _on_from_file() -> void:
	var path: String = SaveManager.store.path_of(SaveStore.EXPORT_FILE)
	if not FileAccess.file_exists(path):
		_preview.text = tr("UI_IMPORT_NO_FILE")
		return
	_input.text = FileAccess.get_file_as_string(path).strip_edges()
	_on_preview()


func _on_preview() -> void:
	_result = SaveManager.preview_import(_input.text)
	_confirm.disabled = not bool(_result.get("ok", false))
	if _confirm.disabled:
		_preview.text = tr("UI_IMPORT_INVALID").format({"reason": _result.get("message", "")})
		return
	var preview: Dictionary = _result["preview"]
	var saved_at: int = int(preview["saved_at_unix"])
	var values: Dictionary = {
		"lifetime": UiFormat.big(preview["lifetime_hashes"] as BigNum),
		"prestiges": preview["prestiges"],
		"playtime": UiFormat.duration(float(preview["playtime_s"])),
		"saved_at":
		Time.get_datetime_string_from_unix_time(saved_at, true) if saved_at > 0 else "?",
	}
	_preview.text = tr("UI_IMPORT_PREVIEW").format(values)


func _on_confirm() -> void:
	if SaveManager.confirm_import(_result):
		close()
	else:
		_preview.text = tr("UI_IMPORT_FAILED")
