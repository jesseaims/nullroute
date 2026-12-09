class_name ModalBase
extends PanelContainer
## Base for full-screen modal dialogs: a dimmed backdrop with a centered panel whose content is
## built by the subclass into `content`. While open, intrusion events are blocked.

const PANEL_WIDTH: int = 1000
const SPACING: int = 28

var content: VBoxContainer


func _init() -> void:
	theme_type_variation = ThemeBuilder.MODAL_BACKDROP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = ThemeBuilder.HIGHLIGHT_PANEL
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	center.add_child(panel)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", SPACING)
	panel.add_child(content)
	visible = false


## Shows the dialog.
func open() -> void:
	show()
	GameService.set_event_blocker(_blocker_id(), true)


## Hides the dialog.
func close() -> void:
	hide()
	GameService.set_event_blocker(_blocker_id(), false)


func _exit_tree() -> void:
	GameService.set_event_blocker(_blocker_id(), false)


func _blocker_id() -> String:
	return "modal_%d" % get_instance_id()
