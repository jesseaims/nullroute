class_name UpgradeCard
extends PanelContainer
## One upgrade: name, short description and buy button. Long-press opens the details.

signal buy_pressed(upgrade_id: String)
signal long_pressed(upgrade_id: String)

const LONG_PRESS_S: float = 0.5
## Finger movement (base-viewport px) that turns a press into a scroll.
const MOVE_TOLERANCE: float = 24.0

var upgrade_id: String = ""
var _def: UpgradeDef
var _press_s: float = -1.0
var _press_at: Vector2 = Vector2.ZERO

@onready var _name_label: Label = %NameLabel
@onready var _desc_label: Label = %DescLabel
@onready var _buy_button: Button = %BuyButton


func _ready() -> void:
	_buy_button.pressed.connect(func() -> void: buy_pressed.emit(upgrade_id))


## Binds the card to an upgrade.
func setup(def: UpgradeDef) -> void:
	_def = def
	upgrade_id = def.id


## Redraws for the upgrade's current `status` (Simulation.UpgradeStatus).
func refresh(sim: Simulation, status: Simulation.UpgradeStatus) -> void:
	if _def == null:
		return
	var teased: bool = status == Simulation.UpgradeStatus.TEASED
	_set_label(_name_label, tr(_def.name_key))
	var desc: String = UiFormat.upgrade_description(_def, sim.content)
	if teased:
		desc = "\n".join(UiFormat.requirements(_def, sim))
	_set_label(_desc_label, desc)
	match status:
		Simulation.UpgradeStatus.OWNED:
			_set_button(tr("UI_UPGRADE_OWNED"), true)
		Simulation.UpgradeStatus.TEASED:
			_set_button(tr("UI_UPGRADE_LOCKED") + "\n" + UiFormat.big(_def.cost), true)
		_:
			_set_button(UiFormat.big(_def.cost), not sim.can_buy_upgrade(upgrade_id))


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_press_s = 0.0 if click.pressed else -1.0
		_press_at = click.position
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _press_s >= 0.0:
		if motion.position.distance_to(_press_at) > MOVE_TOLERANCE:
			_press_s = -1.0


func _process(delta: float) -> void:
	if _press_s < 0.0:
		return
	_press_s += delta
	if _press_s >= LONG_PRESS_S:
		_press_s = -1.0
		long_pressed.emit(upgrade_id)


func _set_button(text: String, disabled: bool) -> void:
	if _buy_button.text != text:
		_buy_button.text = text
	_buy_button.disabled = disabled
	# Affordable upgrades get the filled button: there is no single best pick in this list.
	_buy_button.theme_type_variation = "" if disabled else ThemeBuilder.PRIMARY_BUTTON


static func _set_label(label: Label, text: String) -> void:
	if label.text != text:
		label.text = text
