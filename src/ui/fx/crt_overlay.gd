class_name CrtOverlay
extends ColorRect
## Full-screen CRT post effect (crt.gdshader) over everything else. Input passes through.
## FxDirector adds it to the scene only while it has something to draw.

## A glitch flash finished (FxDirector may remove the overlay again).
signal glitch_ended

const SHADER: Shader = preload("res://src/ui/fx/crt.gdshader")
## Length of a glitch flash.
const GLITCH_S: float = 0.35

var _shader_material := ShaderMaterial.new()
var _glitch_left_s: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shader_material.shader = SHADER
	material = _shader_material
	set_process(false)


## Applies the CRT settings (intensity and part toggles, after the motion and battery rules).
func configure(settings: GameSettings) -> void:
	var intensity: float = settings.crt_intensity if settings.crt_enabled() else 0.0
	_shader_material.set_shader_parameter("intensity", intensity)
	for part: String in ["scanlines", "curvature", "chromatic", "flicker"]:
		_shader_material.set_shader_parameter(part, 1.0 if settings.effect_active(part) else 0.0)
	_shader_material.set_shader_parameter("animate", 1.0 if settings.animated_shaders() else 0.0)


## Starts a glitch flash.
func flash_glitch() -> void:
	_glitch_left_s = GLITCH_S
	_shader_material.set_shader_parameter("glitch", 1.0)
	set_process(true)


## True while a glitch flash runs.
func glitching() -> bool:
	return _glitch_left_s > 0.0


## Current shader parameter value (tests and Diagnostics).
func parameter(name: String) -> Variant:
	return _shader_material.get_shader_parameter(name)


func _process(delta: float) -> void:
	_glitch_left_s = maxf(_glitch_left_s - delta, 0.0)
	_shader_material.set_shader_parameter("glitch", _glitch_left_s / GLITCH_S)
	if _glitch_left_s <= 0.0:
		set_process(false)
		glitch_ended.emit()
