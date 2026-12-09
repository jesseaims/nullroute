class_name UpgradesScreen
extends Control
## Upgrades tab (brief 8.3): filter chips (Available / All / Owned), cards sorted by cost,
## long-press details. Hidden upgrades never show; teased ones show their requirements.

enum Filter { AVAILABLE, ALL, OWNED }

const CARD_SCENE: PackedScene = preload("res://src/ui/screens/upgrade_card.tscn")
const REFRESH_INTERVAL_S: float = 0.2
const HINT_LONG_PRESS: String = "long_press_upgrade"

var _filter: Filter = Filter.AVAILABLE
var _cards: Array[UpgradeCard] = []
var _group: ButtonGroup = ButtonGroup.new()
var _refresh_s: float = 0.0

@onready var _hint_label: Label = %HintLabel
@onready var _empty_label: Label = %EmptyLabel
@onready var _card_list: VBoxContainer = %CardList
@onready var _details: PanelContainer = %Details
@onready var _details_name: Label = %DetailsName
@onready var _details_desc: Label = %DetailsDesc
@onready var _details_req: Label = %DetailsReq
@onready var _details_cost: Label = %DetailsCost


func _ready() -> void:
	var filters: Dictionary[Button, Filter] = {
		%FilterAvailable: Filter.AVAILABLE, %FilterAll: Filter.ALL, %FilterOwned: Filter.OWNED
	}
	for button: Button in filters:
		button.button_group = _group
		var filter: Filter = filters[button]
		button.pressed.connect(func() -> void: _set_filter(filter))
	%DetailsClose.pressed.connect(_details.hide)
	var defs: Array[UpgradeDef] = GameService.content.upgrades.duplicate()
	defs.sort_custom(func(a: UpgradeDef, b: UpgradeDef) -> bool: return a.cost.lt(b.cost))
	for def: UpgradeDef in defs:
		var card: UpgradeCard = CARD_SCENE.instantiate()
		_card_list.add_child(card)
		card.setup(def)
		card.buy_pressed.connect(_on_buy)
		card.long_pressed.connect(_show_details)
		_cards.append(card)
	refresh()
	visibility_changed.connect(_on_visibility_changed)


func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		refresh()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_refresh_s += delta
	if _refresh_s >= REFRESH_INTERVAL_S:
		_refresh_s = 0.0
		refresh()


## Redraws the visible cards from GameService.
func refresh() -> void:
	var sim: Simulation = GameService.sim
	var shown: int = 0
	for card: UpgradeCard in _cards:
		var status: Simulation.UpgradeStatus = sim.upgrade_status(card.upgrade_id)
		var visible_now: bool = _matches(status)
		card.visible = visible_now
		if visible_now:
			card.refresh(sim, status)
			shown += 1
	_empty_label.visible = shown == 0
	_hint_label.visible = (
		shown > 0 and not Disclosure.hint_seen(GameService.state, HINT_LONG_PRESS)
	)


func _matches(status: Simulation.UpgradeStatus) -> bool:
	match _filter:
		Filter.AVAILABLE:
			return status == Simulation.UpgradeStatus.AVAILABLE
		Filter.OWNED:
			return status == Simulation.UpgradeStatus.OWNED
	return status != Simulation.UpgradeStatus.HIDDEN


func _set_filter(filter: Filter) -> void:
	_filter = filter
	refresh()


func _on_buy(upgrade_id: String) -> void:
	GameService.buy_upgrade(upgrade_id)
	refresh()


func _show_details(upgrade_id: String) -> void:
	var sim: Simulation = GameService.sim
	var def: UpgradeDef = sim.content.upgrade(upgrade_id)
	if def == null:
		return
	Disclosure.mark_hint(GameService.state, HINT_LONG_PRESS)
	_details_name.text = tr(def.name_key)
	_details_desc.text = UiFormat.upgrade_description(def, sim.content)
	var requirements: PackedStringArray = UiFormat.requirements(def, sim)
	_details_req.visible = not requirements.is_empty()
	_details_req.text = tr("UI_DETAILS_REQUIRES") + "\n" + "\n".join(requirements)
	_details_cost.text = tr("UI_DETAILS_COST").format({"cost": UiFormat.big(def.cost)})
	_details.show()
	refresh()
