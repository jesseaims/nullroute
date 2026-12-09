class_name TopBar
extends PanelContainer
## Persistent top bar: hashes (big) and rate; tapping it toggles detailed stats (brief 8.2).

const REFRESH_INTERVAL_S: float = 0.1

var _refresh_s: float = 0.0

@onready var _hashes_label: Label = %HashesLabel
@onready var _rate_label: Label = %RateLabel
@onready var _details_label: Label = %DetailsLabel


func _ready() -> void:
	refresh()


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
		_details_label.visible = not _details_label.visible
		refresh()


func _process(delta: float) -> void:
	_refresh_s += delta
	if _refresh_s >= REFRESH_INTERVAL_S:
		_refresh_s = 0.0
		refresh()


## Redraws from GameService.
func refresh() -> void:
	var state: GameState = GameService.state
	_set_text(_hashes_label, UiFormat.big(state.hashes))
	_set_text(_rate_label, UiFormat.rate(GameService.sim.rate()))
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
