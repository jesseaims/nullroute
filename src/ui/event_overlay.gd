class_name EventOverlay
extends Control
## Intrusion event icon (brief 4.8): appears at a random safe position over the screens and
## lasts a few seconds. Tapping it catches the event. Ignores input everywhere else.

signal caught(report: Dictionary)

const BUTTON_SIZE: Vector2 = Vector2(460, 200)
## Keeps the icon away from the screen edges.
const MARGIN: float = 40.0

var _button: Button
var _bar: ProgressBar
var _lifetime_s: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_button = Button.new()
	_button.theme_type_variation = ThemeBuilder.EVENT_BUTTON
	_button.custom_minimum_size = BUTTON_SIZE
	_button.size = BUTTON_SIZE
	_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button.pressed.connect(_on_pressed)
	PressFx.attach(_button)
	add_child(_button)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_button.add_child(_bar)
	_lifetime_s = GameService.content.events.lifetime_s
	_button.hide()
	Events.intrusion_spawned.connect(_on_spawned)
	Events.intrusion_expired.connect(_button.hide)
	Events.state_replaced.connect(_button.hide)


func _process(_delta: float) -> void:
	if not _button.visible:
		return
	if not GameService.director.has_active():
		_button.hide()
		return
	_bar.value = 100.0 * float(GameService.director.active["remaining_s"]) / _lifetime_s


func _on_spawned(event: Dictionary) -> void:
	_button.text = tr(str(event.get("name_key", "")))
	var room: Vector2 = (size - BUTTON_SIZE - Vector2(MARGIN, MARGIN) * 2.0).max(Vector2.ZERO)
	var spot := Vector2(float(event.get("x", 0.5)), float(event.get("y", 0.5)))
	_button.position = Vector2(MARGIN, MARGIN) + room * spot
	_button.show()


func _on_pressed() -> void:
	_button.hide()
	var report: Dictionary = GameService.catch_event()
	if not report.is_empty():
		caught.emit(report)
