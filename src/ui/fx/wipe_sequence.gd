class_name WipeSequence
extends PanelContainer
## The Wipe & Reinstall sequence (brief 9.1): about 3.5 s of fake wipe commands printed line by
## line, then a fade back to the game. It blocks input while it plays; a tap skips it once the
## player has watched it fully one time (flag kept across prestiges). No intrusion event can
## appear while it plays. The Singularity plays the same sequence with SINGULARITY_LINES.

signal finished

const FLAG_SEEN: String = "wipe_sequence_seen"
const EVENT_BLOCKER: String = "wipe_sequence"
const LINES: PackedStringArray = [
	"WIPE_01", "WIPE_02", "WIPE_03", "WIPE_04", "WIPE_05", "WIPE_06", "WIPE_07"
]
const SINGULARITY_LINES: PackedStringArray = [
	"SING_01", "SING_02", "SING_03", "SING_04", "SING_05", "SING_06", "SING_07"
]
const LINE_S: float = 0.4
const HOLD_S: float = 0.6
const FADE_S: float = 0.45

var _playing: bool = false
var _elapsed_s: float = 0.0
var _count: int = 0
var _lines: PackedStringArray = LINES
var _label: Label


func _init() -> void:
	theme_type_variation = ThemeBuilder.BACKDROP_PANEL
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 60)
	add_child(margin)
	_label = UiBuild.label("", ThemeBuilder.ACCENT_LABEL)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	margin.add_child(_label)
	hide()
	set_process(false)


## Plays the sequence for a reset that granted `count` (Zero-Days, or Kernel Fragments with
## SINGULARITY_LINES); `{count}` in the lines shows it.
func play(count: int, lines: PackedStringArray = LINES) -> void:
	_count = count
	_lines = lines
	_elapsed_s = 0.0
	_playing = true
	modulate.a = 1.0
	_label.text = ""
	show()
	set_process(true)
	GameService.set_event_blocker(EVENT_BLOCKER, true)


## True while it plays.
func playing() -> bool:
	return _playing


## Total length in seconds.
static func length_s(line_count: int = LINES.size()) -> float:
	return line_count * LINE_S + HOLD_S + FADE_S


## Ends the sequence now.
func finish() -> void:
	if not _playing:
		return
	_playing = false
	hide()
	set_process(false)
	GameService.set_event_blocker(EVENT_BLOCKER, false)
	finished.emit()


func _exit_tree() -> void:
	GameService.set_event_blocker(EVENT_BLOCKER, false)


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if GameService.state.flags.has(FLAG_SEEN):
		finish()


func _process(delta: float) -> void:
	_elapsed_s += delta
	var shown: int = mini(floori(_elapsed_s / LINE_S) + 1, _lines.size())
	var lines: PackedStringArray = []
	for i: int in shown:
		lines.append("$ " + tr(_lines[i]).format({"count": _count}))
	var text: String = "\n".join(lines)
	if _label.text != text:
		_label.text = text
	var fade_from: float = _lines.size() * LINE_S + HOLD_S
	modulate.a = 1.0 - clampf((_elapsed_s - fade_from) / FADE_S, 0.0, 1.0)
	if _elapsed_s >= length_s(_lines.size()):
		GameService.state.flags[FLAG_SEEN] = true
		finish()
