class_name TopBar
extends PanelContainer
## Persistent top bar: hashes (big), rate, and Credits and Zero-Days once the player has any;
## tapping the currency line opens the Black Market, tapping elsewhere toggles detailed stats
## (brief 8.2).

## The currency line (Credits · Zero-Days) was tapped.
signal currencies_tapped

const REFRESH_INTERVAL_S: float = 0.1

var _refresh_s: float = 0.0
## Hashes count up to big jumps (lump sums, offline gains) instead of snapping.
var _hashes := CountUp.new()

@onready var _hashes_label: Label = %HashesLabel
@onready var _rate_label: Label = %RateLabel
@onready var _currency_label: Label = %CurrencyLabel
@onready var _details_label: Label = %DetailsLabel


func _ready() -> void:
	Events.state_replaced.connect(func() -> void: _hashes.snap(GameService.state.hashes))
	_hashes.snap(GameService.state.hashes)
	refresh()


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
		var on_currencies: bool = (
			_currency_label.visible
			and (_currency_label.get_global_rect().has_point(click.global_position))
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
	_currency_label.visible = currencies
	if currencies:
		var values: Dictionary = {
			"credits": state.credits,
			"zero_days": state.zero_days,
			"kernel": state.kernel_fragments,
		}
		var key: String = "UI_TOP_CURRENCIES"
		if Singularity.discovered(state):
			key = "UI_TOP_CURRENCIES_KERNEL"
		_set_text(_currency_label, tr(key).format(values))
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
