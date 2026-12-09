class_name HoldButton
extends Button
## A button that must be held for `hold_time_s` to confirm (prestige, reset). A fill grows
## while held; releasing early cancels. Emits `confirmed` once per hold.

signal confirmed

@export var hold_time_s: float = 1.5

var _held_s: float = -1.0


func _ready() -> void:
	button_down.connect(_on_down)
	button_up.connect(_on_up)
	set_process(false)


## Fraction of the hold completed (0 when idle).
func progress() -> float:
	return clampf(_held_s / hold_time_s, 0.0, 1.0) if _held_s >= 0.0 else 0.0


func _on_down() -> void:
	if disabled:
		return
	_held_s = 0.0
	set_process(true)


func _on_up() -> void:
	_held_s = -1.0
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	if _held_s < 0.0:
		return
	_held_s += delta
	queue_redraw()
	if _held_s >= hold_time_s:
		_held_s = -1.0
		set_process(false)
		queue_redraw()
		confirmed.emit()


func _draw() -> void:
	var fraction: float = progress()
	if fraction <= 0.0:
		return
	var color: Color = ThemeBuilder.current_colors.get("accent", Color.WHITE)
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * fraction, size.y)), Color(color, 0.35))
