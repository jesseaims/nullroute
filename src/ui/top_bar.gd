class_name TopBar
extends PanelContainer
## Persistent top bar, drawn as a tmux-style status line: hashes (big), rate, and a sunken row of
## labelled segments (Credits, Zero-Days, Kernel Fragments) once the player has any. Tapping the
## segments opens the Black Market, tapping elsewhere toggles detailed stats (brief 8.2).

## The currency line (Credits · Zero-Days) was tapped.
signal currencies_tapped

const REFRESH_INTERVAL_S: float = 0.1

var _refresh_s: float = 0.0
## Hashes count up to big jumps (lump sums, offline gains) instead of snapping.
var _hashes := CountUp.new()
## Segment value labels by currency: "credits", "zero_days", "kernel".
var _values: Dictionary[String, Label] = {}
var _kernel_segment: Control

@onready var _hashes_label: Label = %HashesLabel
@onready var _rate_label: Label = %RateLabel
@onready var _segments: PanelContainer = %Segments
@onready var _details_label: Label = %DetailsLabel


func _ready() -> void:
	var row: HBoxContainer = %SegmentRow
	var names: Dictionary[String, String] = {
		"credits": "UI_TOP_SEG_CREDITS",
		"zero_days": "UI_TOP_SEG_ZERO_DAYS",
		"kernel": "UI_TOP_SEG_KERNEL"
	}
	var looks: Dictionary[String, String] = {
		"credits": ThemeBuilder.WARNING_LABEL,
		"zero_days": ThemeBuilder.INFO_LABEL,
		"kernel": ThemeBuilder.STRONG_LABEL,
	}
	for key: String in names:
		var segment := HBoxContainer.new()
		segment.mouse_filter = Control.MOUSE_FILTER_IGNORE
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment.add_theme_constant_override("separation", 14)
		var name_label: Label = UiBuild.label(tr(names[key]), ThemeBuilder.DIM_LABEL)
		name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		segment.add_child(name_label)
		var value: Label = UiBuild.label("0", looks[key])
		value.autowrap_mode = TextServer.AUTOWRAP_OFF
		segment.add_child(value)
		row.add_child(segment)
		_values[key] = value
		if key == "kernel":
			_kernel_segment = segment
	Events.state_replaced.connect(func() -> void: _hashes.snap(GameService.state.hashes))
	_hashes.snap(GameService.state.hashes)
	refresh()


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
		var on_currencies: bool = (
			_segments.visible and _segments.get_global_rect().has_point(click.global_position)
		)
		if on_currencies:
			currencies_tapped.emit()
			return
		_details_label.visible = not _details_label.visible
		refresh()


func _process(delta: float) -> void:
	_refresh_s += delta
	if _refresh_s >= REFRESH_INTERVAL_S:
		_refresh_s = 0.0
		refresh()
	if _hashes.animating():
		_set_text(_hashes_label, UiFormat.big(_hashes.advance(delta)))


## Redraws from GameService.
func refresh() -> void:
	var state: GameState = GameService.state
	_hashes.enabled = GameService.settings.motion_enabled()
	_hashes.set_target(state.hashes)
	if not _hashes.animating():
		_set_text(_hashes_label, UiFormat.big(_hashes.shown()))
	_set_text(_rate_label, UiFormat.rate(GameService.sim.rate()))
	var currencies: bool = state.credits > 0 or state.zero_days > 0 or state.prestiges > 0
	currencies = currencies or Disclosure.is_unlocked(state, Disclosure.TAB_OPS)
	_segments.visible = currencies
	if currencies:
		_set_text(_values["credits"], str(state.credits))
		_set_text(_values["zero_days"], str(state.zero_days))
		_set_text(_values["kernel"], str(state.kernel_fragments))
		_kernel_segment.visible = Singularity.discovered(state)
	if not _details_label.visible:
		return
	var lines: PackedStringArray = [
		tr("UI_TOP_LIFETIME").format({"value": UiFormat.big(state.lifetime_hashes)}),
		tr("UI_TOP_TAP").format({"value": UiFormat.big(GameService.sim.tap_value())}),
		tr("UI_TOP_PLAYTIME").format({"value": UiFormat.duration(state.playtime_s)}),
	]
	_set_text(_details_label, "\n".join(lines))


static func _set_text(label: Label, text: String) -> void:
	if label.text != text:
		label.text = text
