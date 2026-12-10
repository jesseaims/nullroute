class_name FxDirector
extends Node
## Screen-wide visual effects (brief 9.1), driven by the settings and the Events bus:
## - the CRT overlay, in the scene only while the CRT is on or a glitch flash runs (at 0%
##   intensity it is removed, costing nothing);
## - the digital rain backdrop;
## - glitch flashes on prestige and when an intrusion event appears;
## - a short screen shake on rig milestones and purchases of 100+ rigs.
## Reduce Motion and Battery Saver rules come from GameSettings.

## Quantity bought at once that shakes the screen.
const SHAKE_QUANTITY: int = 100
## Brief 9.1: at most 6 px for 150 ms.
const SHAKE_PX: float = 6.0
const SHAKE_S: float = 0.15
## Rain glyph opacity over the backdrop.
const RAIN_STRENGTH: float = 0.14

var crt: CrtOverlay = CrtOverlay.new()

var _host: Control
var _rain: ColorRect
var _shake_target: Control
var _rain_material := ShaderMaterial.new()
var _shake_left_s: float = 0.0
var _rng := RandomNumberGenerator.new()


## `host` receives the CRT overlay as its last child; `rain` is a full-rect ColorRect behind
## the layout; `shake_target` is the control moved by screen shakes (normally at 0, 0).
func _init(host: Control, rain: ColorRect, shake_target: Control) -> void:
	_host = host
	_rain = rain
	_shake_target = shake_target
	_rain_material.shader = load("res://src/ui/fx/rain.gdshader")
	_rain_material.set_shader_parameter("strength", RAIN_STRENGTH)
	_rain.material = _rain_material
	_rain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	set_process(false)


func _ready() -> void:
	crt.glitch_ended.connect(_sync_crt)
	Events.settings_changed.connect(apply_settings)
	Events.prestiged.connect(func(_zero_days: int) -> void: glitch())
	Events.singularity_performed.connect(func(_fragments: int) -> void: glitch())
	Events.intrusion_spawned.connect(func(_event: Dictionary) -> void: glitch())
	Events.milestone_reached.connect(func(_id: String, _count: int) -> void: shake())
	Events.generator_bought.connect(_on_generator_bought)
	apply_settings()


func _notification(what: int) -> void:
	# The overlay is freed with the host while attached; free it here when it is not.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(crt) and crt.get_parent() == null:
		crt.free()


func _process(delta: float) -> void:
	_shake_left_s = maxf(_shake_left_s - delta, 0.0)
	if _shake_left_s <= 0.0:
		_shake_target.position = Vector2.ZERO
		set_process(false)
		return
	var amount: float = SHAKE_PX * _shake_left_s / SHAKE_S
	_shake_target.position = Vector2(
		_rng.randf_range(-amount, amount), _rng.randf_range(-amount, amount)
	)


## Re-reads the settings and the palette.
func apply_settings() -> void:
	var settings: GameSettings = GameService.settings
	crt.configure(settings)
	_sync_crt()
	_rain.visible = settings.effect_active("rain")
	var accent: Color = ThemeBuilder.current_colors.get("accent", Color.WHITE)
	_rain_material.set_shader_parameter("glyph_color", accent)
	_rain_material.set_shader_parameter("animate", 1.0 if settings.animated_shaders() else 0.0)


## Glitch flash, when the glitch effect is on.
func glitch() -> void:
	if not GameService.settings.effect_active("glitch"):
		return
	crt.flash_glitch()
	_sync_crt()


## Short screen shake, unless Reduce Motion is on.
func shake() -> void:
	if not GameService.settings.motion_enabled():
		return
	_shake_left_s = SHAKE_S
	set_process(true)


## True while the screen shakes.
func shaking() -> bool:
	return _shake_left_s > 0.0


func _sync_crt() -> void:
	var wanted: bool = GameService.settings.crt_enabled() or crt.glitching()
	var attached: bool = crt.get_parent() != null
	if wanted and not attached:
		_host.add_child(crt)
	elif not wanted and attached:
		_host.remove_child(crt)
	if wanted:
		_host.move_child(crt, -1)


func _on_generator_bought(_rig_id: String, quantity: int, automatic: bool) -> void:
	if not automatic and quantity >= SHAKE_QUANTITY:
		shake()
