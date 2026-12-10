class_name PressFx
extends RefCounted
## Press feedback for buttons (brief 9.1): a quick squash and a bright flash on press, eased
## back on release. Reduce Motion keeps the flash and skips the squash.

const PRESSED_SCALE: float = 0.96
const FLASH: Color = Color(1.35, 1.35, 1.35)
const RELEASE_S: float = 0.12


## Adds the feedback to `button`.
static func attach(button: BaseButton) -> void:
	button.button_down.connect(_on_down.bind(button))
	button.button_up.connect(_on_up.bind(button))


static func _on_down(button: BaseButton) -> void:
	if button.disabled:
		return
	button.pivot_offset = button.size / 2.0
	if GameService.settings.motion_enabled():
		button.scale = Vector2(PRESSED_SCALE, PRESSED_SCALE)
	button.self_modulate = FLASH


static func _on_up(button: BaseButton) -> void:
	var tween: Tween = button.create_tween().set_parallel()
	tween.tween_property(button, "scale", Vector2.ONE, RELEASE_S)
	tween.tween_property(button, "self_modulate", Color.WHITE, RELEASE_S)
