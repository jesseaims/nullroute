class_name BootSequence
extends PanelContainer
## First-launch boot sequence (brief 4.14): typewriter console lines, about 15-20 s.
## A tap skips it.

signal finished

const LINES: PackedStringArray = [
	"BOOT_01", "BOOT_02", "BOOT_03", "BOOT_04", "BOOT_05", "BOOT_06", "BOOT_07", "BOOT_08"
]
const CHARS_PER_S: float = 36.0
const LINE_PAUSE_S: float = 0.7
const END_PAUSE_S: float = 1.5
const CURSOR: String = "_"

var _playing: bool = false
var _line: int = 0
var _chars: float = 0.0
var _pause_s: float = 0.0
var _done: PackedStringArray = []

@onready var _text: Label = %BootText


func _ready() -> void:
	hide()


## Starts the sequence from the beginning.
func play() -> void:
	_playing = true
	_line = 0
	_chars = 0.0
	_pause_s = 0.0
	_done.clear()
	_text.text = CURSOR
	show()


## Ends the sequence now.
func finish() -> void:
	if not _playing:
		return
	_playing = false
	hide()
	finished.emit()


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
		finish()


func _process(delta: float) -> void:
	if not _playing:
		return
	if _pause_s > 0.0:
		_pause_s -= delta
		return
	if _line >= LINES.size():
		finish()
		return
	var full: String = tr(LINES[_line])
	_chars += delta * CHARS_PER_S
	var shown: int = mini(floori(_chars), full.length())
	var lines: PackedStringArray = _done.duplicate()
	lines.append(full.substr(0, shown) + CURSOR)
	_text.text = "\n".join(lines)
	if shown >= full.length():
		Audio.play(Audio.BOOT)
		_done.append(full)
		_line += 1
		_chars = 0.0
		_pause_s = END_PAUSE_S if _line >= LINES.size() else LINE_PAUSE_S
