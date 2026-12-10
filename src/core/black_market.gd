class_name BlackMarket
extends RefCounted
## Black Market (brief 4.10): items bought with Credits.
##
## Themes are cosmetic and kept in GameState.themes_owned. Upgrade items are permanent and their
## effects are folded into the Simulation totals. Consumables apply once and only count uses.
## Icon items (home-screen icon variants, Phase 8.4) are owned like upgrades, with no effects.
## Seasonal items (Phase 8.5, themes and icons) are sold for their season's tokens, only while it
## runs (Simulation.season_id). Everything here survives prestige.

enum Status { OWNED, LOCKED, AFFORDABLE, TOO_EXPENSIVE }


## Status of `item_id` for the shop list. `season_id` is the season running now ("" for none):
## seasonal items of another season are LOCKED.
static func status(
	state: GameState, content: ContentDB, item_id: String, season_id: String = ""
) -> Status:
	var item: MarketItemDef = content.market_item(item_id)
	if item == null:
		return Status.LOCKED
	if is_owned(state, item):
		return Status.OWNED
	if not Conditions.all_met(item.requires, state):
		return Status.LOCKED
	if not item.season.is_empty():
		if item.season != season_id:
			return Status.LOCKED
		var tokens: int = Seasons.tokens(state, item.season)
		return Status.AFFORDABLE if tokens >= item.cost_tokens else Status.TOO_EXPENSIVE
	return Status.AFFORDABLE if state.credits >= item.cost_credits else Status.TOO_EXPENSIVE


## True for an owned theme or upgrade. Consumables are never "owned".
static func is_owned(state: GameState, item: MarketItemDef) -> bool:
	match item.kind:
		MarketItemDef.KIND_THEME:
			return owns_theme(state, item.theme)
		MarketItemDef.KIND_UPGRADE, MarketItemDef.KIND_ICON:
			return state.market_items.has(item.id)
	return false


## True when `item_id` can be bought now.
static func can_buy(
	state: GameState, content: ContentDB, item_id: String, season_id: String = ""
) -> bool:
	return status(state, content, item_id, season_id) == Status.AFFORDABLE


## Buys `item_id`. A consumable applies at once (Time Capsule: idle production for
## `grant_production_s`). Returns false (and changes nothing) when it cannot be bought.
static func buy(sim: Simulation, item_id: String) -> bool:
	var state: GameState = sim.state
	if not can_buy(state, sim.content, item_id, sim.season_id):
		return false
	var item: MarketItemDef = sim.content.market_item(item_id)
	if item.season.is_empty():
		state.credits -= item.cost_credits
	else:
		state.season_tokens[item.season] = Seasons.tokens(state, item.season) - item.cost_tokens
	match item.kind:
		MarketItemDef.KIND_THEME:
			state.themes_owned[item.theme] = true
		MarketItemDef.KIND_UPGRADE:
			state.market_items[item.id] = 1
			sim.mark_dirty()
		MarketItemDef.KIND_ICON:
			state.market_items[item.id] = 1
		MarketItemDef.KIND_CONSUMABLE:
			state.market_items[item.id] = int(state.market_items.get(item.id, 0)) + 1
			grant_production(sim, item.grant_production_s)
	return true


## Adds `seconds` of current idle production to the hashes. Returns the amount.
static func grant_production(sim: Simulation, seconds: float) -> BigNum:
	var amount: BigNum = sim.idle_rate().mul_float(maxf(seconds, 0.0))
	sim.state.hashes.add_in_place(amount)
	sim.state.run_hashes.add_in_place(amount)
	sim.state.lifetime_hashes.add_in_place(amount)
	return amount


## Owned icon items, in shop order.
static func owned_icons(state: GameState, content: ContentDB) -> Array[MarketItemDef]:
	var owned: Array[MarketItemDef] = []
	for item: MarketItemDef in content.market_items:
		if item.kind == MarketItemDef.KIND_ICON and is_owned(state, item):
			owned.append(item)
	return owned


## True when `icon_id` ("" is the default icon) may be used.
static func owns_icon(state: GameState, content: ContentDB, icon_id: String) -> bool:
	if icon_id.is_empty():
		return true
	for item: MarketItemDef in owned_icons(state, content):
		if item.icon == icon_id:
			return true
	return false


## True when `theme_id` may be used (the default theme is always owned).
static func owns_theme(state: GameState, theme_id: String) -> bool:
	return theme_id == ContentDB.DEFAULT_THEME or state.themes_owned.has(theme_id)


## The theme to draw with: the equipped one when it exists and is owned, else the default.
static func active_theme(state: GameState, content: ContentDB) -> String:
	var theme_id: String = state.active_theme
	if content.themes.has(theme_id) and owns_theme(state, theme_id):
		return theme_id
	return ContentDB.DEFAULT_THEME


## Equips an owned theme. Returns false for an unknown or locked theme.
static func equip_theme(state: GameState, content: ContentDB, theme_id: String) -> bool:
	if not content.themes.has(theme_id) or not owns_theme(state, theme_id):
		return false
	state.active_theme = "" if theme_id == ContentDB.DEFAULT_THEME else theme_id
	return true


## First Credits theme item (in shop order) whose theme is not owned yet, or null. Loot never
## unlocks seasonal themes.
static func next_locked_theme(state: GameState, content: ContentDB) -> MarketItemDef:
	for item: MarketItemDef in content.market_items:
		if item.kind != MarketItemDef.KIND_THEME or not item.season.is_empty():
			continue
		if not owns_theme(state, item.theme):
			return item
	return null


## Adds one loot fragment. When enough are collected, unlocks the next locked theme and returns
## its id; otherwise returns "".
static func add_fragment(state: GameState, content: ContentDB) -> String:
	var item: MarketItemDef = next_locked_theme(state, content)
	if item == null:
		return ""
	state.theme_fragments += 1
	var needed: int = maxi(int(content.balance.get_float("operations.fragments_per_theme")), 1)
	if state.theme_fragments < needed:
		return ""
	state.theme_fragments -= needed
	state.themes_owned[item.theme] = true
	return item.theme
