class_name FloaterPool
extends Control
## Floating "+N" labels over a control (brief 9.1 juice): a fixed pool of labels that rise and
## fade; when all are busy the oldest is reused, so nothing is created while playing.

const POOL_SIZE: int = 12
const LIFETIME_S: float = 0.8
const RISE_PX: float = 160.0
## Horizontal spread of the spawn point, as a fraction of the width.
const SPREAD: float = 0.35

var _labels: Array[Label] = []
var _ages: Array[float] = []
var _starts: Array[Vector2] = []
var _next: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rng.randomize()
	for i: int in POOL_SIZE:
		var label := Label.new()
		label.theme_type_variation = ThemeBuilder.ACCENT_LABEL
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.hide()
		add_child(label)
		_labels.append(label)
		_ages.append(LIFETIME_S)
		_starts.append(Vector2.ZERO)
	set_process(false)


## Shows `text` rising from a random point near the middle.
func spawn(text: String) -> void:
	var label: Label = _labels[_next]
	var index: int = _next
	_next = (_next + 1) % _labels.size()
	label.text = text
	label.reset_size()
	var x: float = size.x * (0.5 + _rng.randf_range(-SPREAD, SPREAD)) - label.size.x / 2.0
	_starts[index] = Vector2(x, size.y * 0.35)
	_ages[index] = 0.0
	label.position = _starts[index]
	label.modulate.a = 1.0
	label.show()
	set_process(true)


## Labels currently rising.
func active_count() -> int:
	var count: int = 0
	for age: float in _ages:
		if age < LIFETIME_S:
			count += 1
	return count


func _process(delta: float) -> void:
	var busy: bool = false
	for i: int in _labels.size():
		if _ages[i] >= LIFETIME_S:
			continue
		_ages[i] += delta
		var t: float = minf(_ages[i] / LIFETIME_S, 1.0)
		_labels[i].position = _starts[i] - Vector2(0.0, RISE_PX * CountUp.ease_out(t))
		_labels[i].modulate.a = 1.0 - t * t
		if t >= 1.0:
			_labels[i].hide()
		else:
			busy = true
	set_process(busy)
