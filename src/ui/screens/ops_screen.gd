class_name OpsScreen
extends Control
## OPS tab (brief 4.9): running operations in their slots, then a picker for a new one
## (target, duration tier, cost and reward). Operations run on the wall clock; a finished one
## waits here for the player to collect it. A footer explains where Credits are spent.

## Asks main to open MORE → MARKET.
signal market_requested

const REFRESH_INTERVAL_S: float = 0.25
## Collect button pulse (skipped with Reduce Motion).
const PULSE_SPEED: float = 4.0
const PULSE_DEPTH: float = 0.3
const SELECTED_MARK: String = "> "

var _target_id: String = ""
var _tier: int = 0
var _refresh_s: float = 0.0
var _pulse_t: float = 0.0
var _layout_key: String = ""
var _slot_views: Array[Dictionary] = []
var _target_rows: Dictionary[String, TapRow] = {}
var _tier_rows: Array[TapRow] = []

@onready var _slots_label: Label = %SlotsLabel
@onready var _slots_box: VBoxContainer = %SlotsBox
@onready var _targets_box: VBoxContainer = %TargetsBox
@onready var _tiers_box: HBoxContainer = %TiersBox
@onready var _target_desc: Label = %TargetDesc
@onready var _details: Label = %DetailsLabel
@onready var _next_label: Label = %NextTargetLabel
@onready var _fragments_label: Label = %FragmentsLabel
@onready var _start_row: TapRow = TapRow.new()


func _ready() -> void:
	%StartHost.add_child(_start_row)
	var market: TapRow = UiBuild.list_button("UI_OPS_GO_MARKET", market_requested.emit)
	%MarketHost.add_child(market)
	_start_row.tapped.connect(_on_start)
	for tier: int in ContentDB.OPERATION_TIERS:
		var row := TapRow.new()
		row.tapped.connect(_select_tier.bind(tier))
		_tiers_box.add_child(row)
		_tier_rows.append(row)
	Events.state_replaced.connect(_rebuild)
	Events.operation_collected.connect(func(_report: Dictionary) -> void: _rebuild())
	visibility_changed.connect(_on_visibility_changed)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_animate_collect(delta)
	_refresh_s += delta
	if _refresh_s >= REFRESH_INTERVAL_S:
		_refresh_s = 0.0
		refresh()


## Redraws slots, picker and details from GameService (rebuilding rows only when needed).
func refresh() -> void:
	var sim: Simulation = GameService.sim
	var key: String = (
		"%d:%d:%d"
		% [Operations.slot_count(sim), sim.state.operations.size(), _unlocked_targets().size()]
	)
	if key != _layout_key:
		_rebuild()
		return
	var now: int = GameService.now_unix()
	_slots_label.text = tr("UI_OPS_SLOTS").format(
		{"used": sim.state.operations.size(), "total": Operations.slot_count(sim)}
	)
	for i: int in sim.state.operations.size():
		_update_slot(_slot_views[i], sim.state.operations[i], now)
	_update_picker()


## Rebuilds the rows. While hidden it only marks the layout stale; the next refresh rebuilds.
func _rebuild() -> void:
	if not is_node_ready():
		return
	if not is_visible_in_tree():
		_layout_key = ""
		return
	var sim: Simulation = GameService.sim
	_layout_key = (
		"%d:%d:%d"
		% [Operations.slot_count(sim), sim.state.operations.size(), _unlocked_targets().size()]
	)
	UiBuild.clear(_slots_box)
	_slot_views.clear()
	for i: int in sim.state.operations.size():
		_slot_views.append(_add_slot_card(i))
	for i: int in Operations.slot_count(sim) - sim.state.operations.size():
		var empty: PanelContainer = _card()
		empty.theme_type_variation = ThemeBuilder.SUNKEN_PANEL
		empty.add_child(UiBuild.label(tr("UI_OPS_EMPTY_SLOT"), ThemeBuilder.DIM_LABEL, true))
		_slots_box.add_child(empty)
	UiBuild.clear(_targets_box)
	_target_rows.clear()
	var targets: Array[OperationDef] = _unlocked_targets()
	if not targets.is_empty() and _target_index(targets) < 0:
		_target_id = targets[0].id
	for target: OperationDef in targets:
		var row: TapRow = UiBuild.list_button("", _select_target.bind(target.id))
		_targets_box.add_child(row)
		_target_rows[target.id] = row
	refresh()


func _add_slot_card(index: int) -> Dictionary:
	var panel: PanelContainer = _card()
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_PASS
	rows.add_theme_constant_override("separation", 10)
	panel.add_child(rows)
	var name: Label = UiBuild.label("", ThemeBuilder.STRONG_LABEL)
	var info: Label = UiBuild.label("", ThemeBuilder.CAPTION_LABEL)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var time: Label = UiBuild.label("", ThemeBuilder.DIM_LABEL)
	var collect: TapRow = UiBuild.list_button("", _on_collect.bind(index))
	collect.set_style(TapRow.Style.PRIMARY)
	for child: Control in [name, info, bar, time, collect] as Array[Control]:
		rows.add_child(child)
	_slots_box.add_child(panel)
	return {
		"panel": panel, "name": name, "info": info, "bar": bar, "time": time, "collect": collect
	}


func _update_slot(view: Dictionary, slot: Dictionary, now: int) -> void:
	var content: ContentDB = GameService.content
	var target_id: String = str(slot["target"])
	var tier: int = int(slot["tier"])
	var target: OperationDef = content.operation(target_id)
	(view["name"] as Label).text = tr(target.name_key) if target != null else target_id
	var credits: int = Operations.reward(GameService.sim, target_id, tier)
	(view["info"] as Label).text = tr("UI_OPS_SLOT_INFO").format(
		{
			"time": UiFormat.duration(Operations.duration_s(content, target_id, tier)),
			"credits": credits
		}
	)
	(view["bar"] as ProgressBar).value = Operations.progress(slot, now)
	var finished: bool = Operations.is_finished(slot, now)
	var time: Label = view["time"]
	time.visible = not finished
	time.text = tr("UI_OPS_ETA").format(
		{"time": UiFormat.duration(Operations.remaining_s(slot, now))}
	)
	var collect: TapRow = view["collect"]
	collect.visible = finished
	collect.set_text(tr("UI_OPS_COLLECT").format({"credits": credits}))


func _update_picker() -> void:
	var sim: Simulation = GameService.sim
	var content: ContentDB = GameService.content
	for target_id: String in _target_rows:
		var target: OperationDef = content.operation(target_id)
		var mark: String = SELECTED_MARK if target_id == _target_id else ""
		_target_rows[target_id].set_text(mark + tr(target.name_key))
		_target_rows[target_id].set_style(_pick_style(target_id == _target_id))
	for tier: int in _tier_rows.size():
		var seconds: int = Operations.duration_s(content, _target_id, tier)
		var mark: String = SELECTED_MARK if tier == _tier else ""
		_tier_rows[tier].set_text(mark + UiFormat.duration(seconds))
		_tier_rows[tier].set_style(_pick_style(tier == _tier))
	var chosen: OperationDef = content.operation(_target_id)
	_target_desc.text = tr(chosen.desc_key) if chosen != null else ""
	_details.visible = chosen != null
	if chosen != null:
		var loot: float = float(chosen.tiers[_tier].get("loot_chance", 0.0))
		_details.text = (
			tr("UI_OPS_DETAILS")
			. format(
				{
					"cost": UiFormat.big(Operations.cost(sim, _target_id, _tier)),
					"credits": Operations.reward(sim, _target_id, _tier),
					"time": UiFormat.duration(Operations.duration_s(content, _target_id, _tier)),
					"pct": roundi(loot * 100.0),
				}
			)
		)
	_start_row.visible = chosen != null
	var error: int = Operations.start_error(sim, _target_id, _tier)
	_start_row.set_text(_start_text(error))
	_start_row.set_style(TapRow.Style.PRIMARY if error == Operations.OK else TapRow.Style.OFF)
	_update_footer()


func _update_footer() -> void:
	var state: GameState = GameService.state
	var content: ContentDB = GameService.content
	var next: OperationDef = null
	for target: OperationDef in content.operations:
		if not Operations.target_unlocked(state, target):
			next = target
			break
	_next_label.visible = next != null
	if next != null:
		_next_label.text = tr("UI_OPS_NEXT_TARGET").format(
			{"value": UiFormat.big(next.unlock_lifetime_hashes)}
		)
	var has_locked_theme: bool = BlackMarket.next_locked_theme(state, content) != null
	_fragments_label.visible = has_locked_theme
	_fragments_label.text = (
		tr("UI_OPS_FRAGMENTS")
		. format(
			{
				"count": state.theme_fragments,
				"needed": int(content.balance.get_float("operations.fragments_per_theme")),
			}
		)
	)


static func _pick_style(selected: bool) -> TapRow.Style:
	return TapRow.Style.SELECTED if selected else TapRow.Style.TINT


func _start_text(error: int) -> String:
	match error:
		Operations.ERR_NO_SLOT:
			return tr("UI_OPS_NO_SLOT")
		Operations.ERR_TOO_EXPENSIVE:
			var cost: BigNum = Operations.cost(GameService.sim, _target_id, _tier)
			return tr("UI_OPS_NEED").format({"cost": UiFormat.big(cost)})
		Operations.OK:
			return tr("UI_OPS_START")
	return tr("UI_UPGRADE_LOCKED")


func _animate_collect(delta: float) -> void:
	_pulse_t += delta
	var alpha: float = 1.0
	if not GameService.settings.reduce_motion:
		alpha = 1.0 - PULSE_DEPTH * (0.5 + 0.5 * sin(_pulse_t * PULSE_SPEED))
	for view: Dictionary in _slot_views:
		(view["collect"] as TapRow).modulate.a = alpha


func _unlocked_targets() -> Array[OperationDef]:
	var result: Array[OperationDef] = []
	for target: OperationDef in GameService.content.operations:
		if Operations.target_unlocked(GameService.state, target):
			result.append(target)
	return result


func _target_index(targets: Array[OperationDef]) -> int:
	for i: int in targets.size():
		if targets[i].id == _target_id:
			return i
	return -1


func _card() -> PanelContainer:
	# Cards let drags through to the scroll container (see UiBuild).
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return panel


func _select_target(target_id: String) -> void:
	_target_id = target_id
	_update_picker()


func _select_tier(tier: int) -> void:
	_tier = tier
	_update_picker()


func _on_start() -> void:
	if GameService.start_operation(_target_id, _tier):
		_rebuild()


func _on_collect(index: int) -> void:
	GameService.collect_operation(index)


func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		refresh()
