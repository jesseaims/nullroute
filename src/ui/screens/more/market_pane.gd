class_name MarketPane
extends VBoxContainer
## Black Market (brief 4.10): themes with color swatches (equip, buy or try for a few seconds),
## then permanent upgrades, consumables and home-screen icons (with a preview; chosen in
## Settings). Prices are in Credits.

signal toast_requested(text: String)

## Colors shown as swatches on each theme card.
const SWATCHES: Array[String] = ["background", "panel", "text", "accent", "warning"]
const SWATCH_SIZE: Vector2 = Vector2(56, 56)
## Side of the icon previews on icon item cards.
const ICON_PREVIEW_SIDE: float = 144.0

var _credits: Label
var _cards: Dictionary[String, Dictionary] = {}


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	_credits = UiBuild.label("", ThemeBuilder.ACCENT_LABEL)
	add_child(_credits)
	add_child(UiBuild.label(tr("UI_MARKET_THEMES"), ThemeBuilder.HEADER_LABEL))
	var content: ContentDB = GameService.content
	_add_theme_card(ContentDB.DEFAULT_THEME, null)
	for item: MarketItemDef in content.market_items:
		if item.kind == MarketItemDef.KIND_THEME:
			_add_theme_card(item.theme, item)
	add_child(UiBuild.label(tr("UI_MARKET_ITEMS"), ThemeBuilder.HEADER_LABEL))
	for item: MarketItemDef in content.market_items:
		if item.kind != MarketItemDef.KIND_THEME and item.kind != MarketItemDef.KIND_ICON:
			_add_item_card(item)
	add_child(UiBuild.label(tr("UI_MARKET_ICONS"), ThemeBuilder.HEADER_LABEL))
	for item: MarketItemDef in content.market_items:
		if item.kind == MarketItemDef.KIND_ICON:
			_add_item_card(item)


## Redraws prices, ownership and the equipped theme.
func refresh() -> void:
	var state: GameState = GameService.state
	var content: ContentDB = GameService.content
	_credits.text = tr("UI_MARKET_CREDITS").format({"credits": state.credits})
	var active: String = BlackMarket.active_theme(state, content)
	for card_id: String in _cards:
		var card: Dictionary = _cards[card_id]
		var item: MarketItemDef = card["item"]
		var action: TapRow = card["action"]
		var try_row: TapRow = card.get("try")
		if item != null and item.kind != MarketItemDef.KIND_THEME:
			action.set_text(_item_text(state, content, item))
			if item.kind == MarketItemDef.KIND_ICON:
				# Special icons stay hidden until their condition holds (first reset, ...).
				var status: BlackMarket.Status = BlackMarket.status(state, content, item.id)
				(card["panel"] as Control).visible = status != BlackMarket.Status.LOCKED
			continue
		var owned: bool = BlackMarket.owns_theme(state, card_id)
		if card_id == active:
			action.set_text(tr("UI_MARKET_EQUIPPED"))
		elif owned:
			action.set_text(tr("UI_MARKET_EQUIP"))
		else:
			action.set_text(_item_text(state, content, item))
		if try_row != null:
			try_row.visible = not owned


func _item_text(state: GameState, content: ContentDB, item: MarketItemDef) -> String:
	match BlackMarket.status(state, content, item.id):
		BlackMarket.Status.OWNED:
			return tr("UI_UPGRADE_OWNED")
		BlackMarket.Status.LOCKED:
			return tr("UI_UPGRADE_LOCKED")
	return tr("UI_MARKET_BUY").format({"credits": item.cost_credits})


func _add_theme_card(theme_id: String, item: MarketItemDef) -> void:
	var content: ContentDB = GameService.content
	var rows: VBoxContainer = _card_rows()
	rows.add_child(
		UiBuild.label(tr(str(content.themes[theme_id]["name_key"])), ThemeBuilder.ACCENT_LABEL)
	)
	if item != null:
		rows.add_child(UiBuild.label(tr(item.desc_key), ThemeBuilder.DIM_LABEL))
	var swatches := HBoxContainer.new()
	swatches.mouse_filter = Control.MOUSE_FILTER_PASS
	swatches.add_theme_constant_override("separation", 8)
	var colors: Dictionary = content.themes[theme_id]["colors"]
	for key: String in SWATCHES:
		var swatch := ColorRect.new()
		swatch.color = colors[key]
		swatch.custom_minimum_size = SWATCH_SIZE
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		swatches.add_child(swatch)
	rows.add_child(swatches)
	var action: TapRow = UiBuild.list_button("", _on_theme_action.bind(theme_id, item))
	var card: Dictionary = {"item": item, "action": action}
	if item != null:
		var try_row: TapRow = UiBuild.list_button(tr("UI_MARKET_TRY"), _on_try.bind(theme_id))
		rows.add_child(UiBuild.row([action, try_row] as Array[Control]))
		card["try"] = try_row
	else:
		rows.add_child(action)
	_cards[theme_id] = card


func _add_item_card(item: MarketItemDef) -> void:
	var rows: VBoxContainer = _card_rows()
	rows.add_child(UiBuild.label(tr(item.name_key), ThemeBuilder.ACCENT_LABEL))
	rows.add_child(UiBuild.label(tr(item.desc_key), ThemeBuilder.DIM_LABEL))
	if item.kind == MarketItemDef.KIND_ICON:
		var preview: TextureRect = UiBuild.app_icon_preview(item.icon, ICON_PREVIEW_SIDE)
		preview.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		rows.add_child(preview)
	var action: TapRow = UiBuild.list_button("", _on_buy.bind(item.id))
	rows.add_child(action)
	_cards[item.id] = {"item": item, "action": action, "panel": rows.get_parent()}


func _card_rows() -> VBoxContainer:
	# Cards let drags through to the scroll container (see UiBuild).
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_PASS
	rows.add_theme_constant_override("separation", 10)
	panel.add_child(rows)
	add_child(panel)
	return rows


func _on_theme_action(theme_id: String, item: MarketItemDef) -> void:
	if BlackMarket.owns_theme(GameService.state, theme_id):
		GameService.equip_theme(theme_id)
	elif item != null and not GameService.buy_market_item(item.id):
		toast_requested.emit(tr("UI_MARKET_CANNOT_BUY"))
	refresh()


func _on_try(theme_id: String) -> void:
	Events.theme_preview_requested.emit(theme_id)


func _on_buy(item_id: String) -> void:
	if not GameService.buy_market_item(item_id):
		toast_requested.emit(tr("UI_MARKET_CANNOT_BUY"))
	refresh()
