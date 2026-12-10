class_name MarketPane
extends VBoxContainer
## Black Market (brief 4.10): the running season's shop first (Phase 8.5: its theme and icon,
## for its tokens), or a line about the next season; then themes with color swatches (equip,
## buy or try for a few seconds), permanent upgrades, consumables and home-screen icons (with a
## preview; chosen in Settings). Prices are in Credits. Owned seasonal themes and icons join the
## regular lists, so they stay usable after their season. The cards are rebuilt when the season
## or the owned seasonal items change.

signal toast_requested(text: String)

## Colors shown as swatches on each theme card.
const SWATCHES: Array[String] = ["background", "panel", "text", "accent", "warning"]
const SWATCH_SIZE: Vector2 = Vector2(56, 56)
## Outline and corner of the swatches, so dark ones stay visible on a dark card.
const SWATCH_BORDER: int = 3
const SWATCH_RADIUS: int = 14
## Side of the icon previews on icon item cards.
const ICON_PREVIEW_SIDE: float = 144.0

var _credits: Label
var _tokens: Label
var _cards: Dictionary[String, Dictionary] = {}
## Season and owned seasonal items the cards were built for (see _layout_key).
var _built_for: String = ""


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	_build()


## Redraws prices, ownership and the equipped theme (rebuilding the cards when needed).
func refresh() -> void:
	if _layout_key() != _built_for:
		_build()
	var state: GameState = GameService.state
	var content: ContentDB = GameService.content
	var season: SeasonDef = content.season(GameService.sim.season_id)
	_credits.text = tr("UI_MARKET_CREDITS").format({"credits": state.credits})
	if season != null:
		var values: Dictionary = {
			"token": tr(season.token_key), "count": Seasons.tokens(state, season.id)
		}
		_tokens.text = tr("UI_SEASON_TOKENS").format(values)
	var active: String = BlackMarket.active_theme(state, content)
	for card_id: String in _cards:
		var card: Dictionary = _cards[card_id]
		var item: MarketItemDef = card["item"]
		var action: TapRow = card["action"]
		var try_row: TapRow = card.get("try")
		if item != null and item.kind != MarketItemDef.KIND_THEME:
			action.set_text(_item_text(state, content, item))
			action.set_style(_buy_style(state, content, item))
			if item.kind == MarketItemDef.KIND_ICON and item.season.is_empty():
				# Special icons stay hidden until their condition holds (first reset, ...).
				var status: BlackMarket.Status = BlackMarket.status(state, content, item.id)
				(card["panel"] as Control).visible = status != BlackMarket.Status.LOCKED
			continue
		var owned: bool = BlackMarket.owns_theme(state, card["theme"])
		if card["theme"] == active:
			action.set_text(tr("UI_MARKET_EQUIPPED"))
			action.set_style(TapRow.Style.SELECTED)
		elif owned:
			action.set_text(tr("UI_MARKET_EQUIP"))
			action.set_style(TapRow.Style.TINT)
		else:
			action.set_text(_item_text(state, content, item))
			action.set_style(_buy_style(state, content, item))
		if try_row != null:
			try_row.visible = not owned


func _build() -> void:
	UiBuild.clear(self)
	_cards.clear()
	_built_for = _layout_key()
	var content: ContentDB = GameService.content
	var state: GameState = GameService.state
	var season: SeasonDef = content.season(GameService.sim.season_id)
	if season != null:
		_add_season(season)
	else:
		var next: SeasonDef = GameService.next_season()
		if next != null:
			var values: Dictionary = {
				"name": tr(next.name_key), "start": UiFormat.month_day(next.start)
			}
			add_child(UiBuild.label(tr("UI_SEASON_NEXT").format(values), ThemeBuilder.DIM_LABEL))
	_credits = UiBuild.label("", ThemeBuilder.WARNING_LABEL)
	add_child(_credits)
	add_child(UiBuild.label(tr("UI_MARKET_THEMES"), ThemeBuilder.HEADER_LABEL))
	_add_theme_card(ContentDB.DEFAULT_THEME, null)
	for item: MarketItemDef in content.market_items:
		if item.kind == MarketItemDef.KIND_THEME and _in_regular_list(state, item):
			_add_theme_card(item.theme, item)
	add_child(UiBuild.label(tr("UI_MARKET_ITEMS"), ThemeBuilder.HEADER_LABEL))
	for item: MarketItemDef in content.market_items:
		if item.kind != MarketItemDef.KIND_THEME and item.kind != MarketItemDef.KIND_ICON:
			_add_item_card(item)
	add_child(UiBuild.label(tr("UI_MARKET_ICONS"), ThemeBuilder.HEADER_LABEL))
	for item: MarketItemDef in content.market_items:
		if item.kind == MarketItemDef.KIND_ICON and _in_regular_list(state, item):
			_add_item_card(item)


## The season's header, description, tokens and shop.
func _add_season(season: SeasonDef) -> void:
	add_child(
		UiBuild.label(
			tr("UI_MARKET_SEASON").format({"name": tr(season.name_key)}), ThemeBuilder.HEADER_LABEL
		)
	)
	add_child(UiBuild.label(tr(season.desc_key)))
	var values: Dictionary = {
		"end": UiFormat.month_day(season.end),
		"bonus": roundi((GameService.sim.season_mult - 1.0) * 100.0),
		"token": tr(season.token_key),
	}
	add_child(UiBuild.label(tr("UI_SEASON_DATES").format(values), ThemeBuilder.DIM_LABEL))
	_tokens = UiBuild.label("", ThemeBuilder.ACCENT_LABEL)
	add_child(_tokens)
	for item: MarketItemDef in Seasons.shop(GameService.content, season.id):
		if item.kind == MarketItemDef.KIND_THEME:
			_add_theme_card(item.theme, item)
		else:
			_add_item_card(item)


## Regular items, plus seasonal ones already owned (listed after their season too).
func _in_regular_list(state: GameState, item: MarketItemDef) -> bool:
	if item.season.is_empty():
		return true
	return item.season != GameService.sim.season_id and BlackMarket.is_owned(state, item)


## Changes when the cards must be rebuilt: the season, or which seasonal items are owned.
func _layout_key() -> String:
	var parts: PackedStringArray = [GameService.sim.season_id]
	for item: MarketItemDef in GameService.content.market_items:
		if not item.season.is_empty() and BlackMarket.is_owned(GameService.state, item):
			parts.append(item.id)
	return ",".join(parts)


## Tinted when the item can be bought now (a list of offers has no single main action), dimmed
## when owned, locked or too expensive.
func _buy_style(state: GameState, content: ContentDB, item: MarketItemDef) -> TapRow.Style:
	var status: BlackMarket.Status = BlackMarket.status(
		state, content, item.id, GameService.sim.season_id
	)
	return TapRow.Style.TINT if status == BlackMarket.Status.AFFORDABLE else TapRow.Style.OFF


func _item_text(state: GameState, content: ContentDB, item: MarketItemDef) -> String:
	match BlackMarket.status(state, content, item.id, GameService.sim.season_id):
		BlackMarket.Status.OWNED:
			return tr("UI_UPGRADE_OWNED")
		BlackMarket.Status.LOCKED:
			return tr("UI_UPGRADE_LOCKED")
	if not item.season.is_empty():
		var season: SeasonDef = content.season(item.season)
		var values: Dictionary = {"cost": item.cost_tokens, "token": tr(season.token_key)}
		return tr("UI_SEASON_BUY").format(values)
	return tr("UI_MARKET_BUY").format({"credits": item.cost_credits})


func _add_theme_card(theme_id: String, item: MarketItemDef) -> void:
	var content: ContentDB = GameService.content
	var rows: VBoxContainer = _card_rows()
	rows.add_child(
		UiBuild.label(tr(str(content.themes[theme_id]["name_key"])), ThemeBuilder.STRONG_LABEL)
	)
	if item != null:
		rows.add_child(UiBuild.label(tr(item.desc_key), ThemeBuilder.DIM_LABEL))
	var swatches := HBoxContainer.new()
	swatches.mouse_filter = Control.MOUSE_FILTER_PASS
	swatches.add_theme_constant_override("separation", 12)
	var colors: Dictionary = content.themes[theme_id]["colors"]
	var outline: Color = ThemeBuilder.current_colors.get("border", Color.GRAY)
	for key: String in SWATCHES:
		var box := StyleBoxFlat.new()
		box.bg_color = colors[key]
		box.border_color = outline
		box.set_border_width_all(SWATCH_BORDER)
		box.set_corner_radius_all(SWATCH_RADIUS)
		box.anti_aliasing = true
		var swatch := Panel.new()
		swatch.add_theme_stylebox_override("panel", box)
		swatch.custom_minimum_size = SWATCH_SIZE
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		swatches.add_child(swatch)
	rows.add_child(swatches)
	var action: TapRow = UiBuild.list_button("", _on_theme_action.bind(theme_id, item))
	var card: Dictionary = {"item": item, "action": action, "theme": theme_id}
	if item != null:
		var try_row: TapRow = UiBuild.list_button(tr("UI_MARKET_TRY"), _on_try.bind(theme_id))
		try_row.set_style(TapRow.Style.GHOST)
		rows.add_child(UiBuild.row([action, try_row] as Array[Control]))
		card["try"] = try_row
	else:
		rows.add_child(action)
	_cards[theme_id] = card


func _add_item_card(item: MarketItemDef) -> void:
	var rows: VBoxContainer = _card_rows()
	rows.add_child(UiBuild.label(tr(item.name_key), ThemeBuilder.STRONG_LABEL))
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
