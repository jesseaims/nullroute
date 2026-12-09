class_name LoadFailedDialog
extends ModalBase
## Shown when saves exist but none could be read (brief 7.2): retry, import a backup string, or
## start fresh after a hold-to-confirm. Nothing is ever deleted.

signal import_requested

var _fresh_button: HoldButton
var _status: Label


func _ready() -> void:
	content.add_child(UiBuild.label(tr("UI_LOAD_FAILED_TITLE"), ThemeBuilder.HEADER_LABEL, true))
	content.add_child(UiBuild.label(tr("UI_LOAD_FAILED_BODY")))
	_status = UiBuild.label("", ThemeBuilder.WARNING_LABEL)
	content.add_child(_status)
	content.add_child(UiBuild.button(tr("UI_RETRY"), _on_retry))
	content.add_child(UiBuild.button(tr("UI_IMPORT"), _on_import))
	content.add_child(UiBuild.button(tr("UI_START_FRESH"), _on_start_fresh))
	_fresh_button = UiBuild.hold_button(tr("UI_HOLD_START_FRESH"), _on_fresh_confirmed)
	_fresh_button.hide()
	content.add_child(_fresh_button)


func _on_retry() -> void:
	var result: Dictionary = SaveManager.retry_load()
	if bool(result.get("ok", false)):
		close()
	else:
		_status.text = tr("UI_LOAD_STILL_FAILING")


func _on_import() -> void:
	close()
	import_requested.emit()


func _on_start_fresh() -> void:
	_fresh_button.show()


func _on_fresh_confirmed() -> void:
	SaveManager.start_fresh_confirmed()
	close()
