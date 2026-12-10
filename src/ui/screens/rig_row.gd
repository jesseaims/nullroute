class_name RigRow
extends PanelContainer
## One rig in the Rigs list: glyph, name, owned and production, milestone bar, buy button.
## Unrevealed rigs show "???". The best-payback rig is highlighted.

signal buy_pressed(rig_id: String)

var _gen: GeneratorDef

@onready var _glyph_label: Label = %GlyphLabel
@onready var _name_label: Label = %NameLabel
@onready var _info_label: Label = %InfoLabel
@onready var _milestone_bar: ProgressBar = %MilestoneBar
@onready var _milestone_label: Label = %MilestoneLabel
@onready var _buy_button: Button = %BuyButton
@onready var _best_tag: Label = %BestTag


func _ready() -> void:
	_buy_button.pressed.connect(func() -> void: buy_pressed.emit(_gen.id if _gen else ""))
	PressFx.attach(_buy_button)


## Binds the row to a rig.
func setup(gen: GeneratorDef) -> void:
	_gen = gen


## Id of the bound rig ("" before setup).
func rig_id() -> String:
	return _gen.id if _gen else ""


## Redraws for the buy `mode` (Economy quantities); highlights when `best_id` is this rig.
## Unrevealed rigs show as "???" (the screen shows only the first of them).
func refresh(sim: Simulation, mode: int, best_id: String) -> void:
	if _gen == null:
		return
	if not sim.is_generator_revealed(_gen.id):
		_show_locked()
		return
	var owned: int = sim.state.owned(_gen.id)
	var best: bool = best_id == _gen.id
	theme_type_variation = ThemeBuilder.HIGHLIGHT_PANEL if best else &""
	_set_label(_glyph_label, Glyphs.for_id(_gen.glyph))
	_set_label(_name_label, tr(_gen.name_key))
	var production: String = UiFormat.rate(sim.generator_production(_gen.id))
	_set_label(_info_label, tr("UI_RIG_INFO").format({"owned": owned, "rate": production}))
	var next: int = Economy.next_milestone(_gen, owned)
	_milestone_bar.visible = next > 0
	_milestone_bar.value = Economy.milestone_progress(_gen, owned) * _milestone_bar.max_value
	var milestone: String = tr("UI_RIG_MILESTONE_DONE")
	if next > 0:
		milestone = tr("UI_RIG_MILESTONE").format({"count": next})
	_best_tag.visible = best
	_set_label(_milestone_label, milestone)
	var quantity: int = sim.quantity_for_mode(_gen.id, mode)
	var cost: BigNum = sim.generator_cost(_gen.id, quantity)
	_set_button(tr("UI_BUY_QTY").format({"qty": quantity}) + "\n" + UiFormat.big(cost))
	_buy_button.disabled = sim.state.hashes.lt(cost)
	# The best-value rig gets the one filled buy button; the others stay tinted.
	_buy_button.theme_type_variation = (
		ThemeBuilder.PRIMARY_BUTTON if best and not _buy_button.disabled else ""
	)


func _show_locked() -> void:
	theme_type_variation = &""
	_best_tag.visible = false
	_set_label(_glyph_label, Glyphs.UNKNOWN)
	_set_label(_name_label, tr("UI_RIG_LOCKED"))
	_set_label(_info_label, "")
	_set_label(_milestone_label, "")
	_milestone_bar.visible = false
	_set_button(tr("UI_RIG_LOCKED"))
	_buy_button.disabled = true


func _set_button(text: String) -> void:
	if _buy_button.text != text:
		_buy_button.text = text


static func _set_label(label: Label, text: String) -> void:
	if label.text != text:
		label.text = text
