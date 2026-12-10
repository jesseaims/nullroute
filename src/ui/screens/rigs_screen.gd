class_name RigsScreen
extends VBoxContainer
## Rigs tab (brief 8.3): buy-mode toggle (x1/x10/x100/MAX) and one row per rig.

const ROW_SCENE: PackedScene = preload("res://src/ui/screens/rig_row.tscn")
const REFRESH_INTERVAL_S: float = 0.1

var _mode: int = 1
var _rows: Array[RigRow] = []
var _group: ButtonGroup = ButtonGroup.new()
var _refresh_s: float = 0.0

@onready var _rig_list: VBoxContainer = %RigList


func _ready() -> void:
	var modes: Dictionary[Button, int] = {
		%ModeX1: 1, %ModeX10: 10, %ModeX100: 100, %ModeMax: Economy.BUY_MAX
	}
	for button: Button in modes:
		button.button_group = _group
		var mode: int = modes[button]
		button.pressed.connect(func() -> void: _set_mode(mode))
	for gen: GeneratorDef in GameService.content.generators:
		var row: RigRow = ROW_SCENE.instantiate()
		_rig_list.add_child(row)
		row.setup(gen)
		row.buy_pressed.connect(_on_buy)
		_rows.append(row)
	_apply_default_mode()
	visibility_changed.connect(_on_visibility_changed)
	Events.state_replaced.connect(_apply_default_mode)
	Events.exploit_bought.connect(func(_id: String) -> void: _apply_default_mode())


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


## Redraws every row from GameService.
func refresh() -> void:
	var sim: Simulation = GameService.sim
	var best: String = Advisor.best_payback_rig(sim)
	var locked_shown: bool = false
	for row: RigRow in _rows:
		var revealed: bool = sim.is_generator_revealed(row.rig_id())
		row.visible = revealed or not locked_shown
		locked_shown = locked_shown or not revealed
		if row.visible:
			row.refresh(sim, _mode, best)


## MAX when the buy_max_default unlock is owned, otherwise x1.
func _apply_default_mode() -> void:
	var unlocks: Dictionary[String, bool] = GameService.sim.totals().unlocks
	var max_default: bool = unlocks.has(EffectTotals.UNLOCK_BUY_MAX_DEFAULT)
	var chosen: Button = %ModeMax if max_default else %ModeX1
	# set_pressed_no_signal does not release the other buttons of the group (x1 stayed lit).
	for button: Button in [%ModeX1, %ModeX10, %ModeX100, %ModeMax] as Array[Button]:
		button.set_pressed_no_signal(button == chosen)
	_set_mode(Economy.BUY_MAX if max_default else 1)


func _set_mode(mode: int) -> void:
	_mode = mode
	refresh()


func _on_buy(rig_id: String) -> void:
	if rig_id.is_empty():
		return
	GameService.buy_generator(rig_id, GameService.sim.quantity_for_mode(rig_id, _mode))
	refresh()
