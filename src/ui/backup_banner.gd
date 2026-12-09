class_name BackupBanner
extends PanelContainer
## "Back up your save" banner (brief 7.3): export now, remind me later (snooze) or dismiss.

signal toast_requested(text: String)

var _built: bool = false


## Shows the banner.
func present() -> void:
	if not _built:
		_build()
	show()


func _build() -> void:
	_built = true
	var rows := VBoxContainer.new()
	add_child(rows)
	rows.add_child(UiBuild.label("UI_BACKUP_REMINDER", ThemeBuilder.WARNING_LABEL))
	var export_now: Button = UiBuild.button("UI_EXPORT", _on_export)
	var later: Button = UiBuild.button("UI_LATER", _on_later)
	var dismiss: Button = UiBuild.button("UI_DISMISS", _on_dismiss)
	rows.add_child(UiBuild.row([export_now, later, dismiss] as Array[Control]))


func _on_export() -> void:
	var text: String = SaveManager.export_save()
	DisplayServer.clipboard_set(text)
	toast_requested.emit(tr("TOAST_EXPORTED").format({"size": text.length()}))
	hide()


func _on_later() -> void:
	var hours: float = GameService.content.balance.get_float(
		"features.backup_reminder_snooze_hours"
	)
	BackupReminder.snooze(GameService.state.flags, SaveManager.now_unix(), hours)
	SaveManager.save_now("backup_snooze")
	hide()


func _on_dismiss() -> void:
	BackupReminder.dismiss(GameService.state.flags)
	SaveManager.save_now("backup_dismiss")
	hide()
