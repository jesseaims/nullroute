class_name Seasons
extends RefCounted
## Seasonal events (Phase 8.5). A season runs between two calendar days of the player's local
## date every year (data/seasons.json). While it runs: production gets
## `seasons.production_mult`, intrusion events take the season's names and each caught event
## grants a few of its tokens, and its shop (seasonal Black Market items) sells a theme and an
## icon for those tokens. Tokens and rewards are kept forever, across prestiges; a missed
## reward can be bought when the season comes back. The date is injected (month, day).

## Days in a leap year (ContentDB.DAYS_IN_MONTH allows February 29).
const DAYS_PER_YEAR: int = 366


## The season running on [param month]/[param day], or null.
static func active(content: ContentDB, month: int, day: int) -> SeasonDef:
	for entry: SeasonDef in content.seasons:
		if entry.contains(month, day):
			return entry
	return null


## The season that starts next after [param month]/[param day] (not counting one running on that
## day), or null when there are no seasons.
static func next(content: ContentDB, month: int, day: int) -> SeasonDef:
	var today: int = _day_of_year(Vector2i(month, day))
	var best: SeasonDef = null
	var best_wait: int = 0
	for entry: SeasonDef in content.seasons:
		var wait: int = posmod(_day_of_year(entry.start) - today, DAYS_PER_YEAR)
		if wait == 0:
			wait = DAYS_PER_YEAR
		if best == null or wait < best_wait:
			best = entry
			best_wait = wait
	return best


## Production multiplier while `season` runs (1.0 when it is null).
static func production_mult(content: ContentDB, season: SeasonDef) -> float:
	if season == null:
		return 1.0
	return content.balance.get_float("seasons.production_mult", 1.0)


## Tokens of `season_id` the player holds.
static func tokens(state: GameState, season_id: String) -> int:
	return int(state.season_tokens.get(season_id, 0))


## Grants the tokens for one caught intrusion event. Returns how many.
static func award(state: GameState, season: SeasonDef, rng: RandomNumberGenerator) -> int:
	var amount: int = rng.randi_range(season.tokens_min, season.tokens_max)
	state.season_tokens[season.id] = tokens(state, season.id) + amount
	return amount


## Seasonal market items of `season_id`, in shop order.
static func shop(content: ContentDB, season_id: String) -> Array[MarketItemDef]:
	var items: Array[MarketItemDef] = []
	for item: MarketItemDef in content.market_items:
		if item.season == season_id and not season_id.is_empty():
			items.append(item)
	return items


## Day of the year of [month, day] in a leap year (only used to order dates).
static func _day_of_year(date: Vector2i) -> int:
	var total: int = date.y
	for month: int in range(1, date.x):
		total += ContentDB.DAYS_IN_MONTH[month - 1]
	return total


## Event name key for a spawn while `season` runs, picked with `rng`.
static func event_name_key(season: SeasonDef, rng: RandomNumberGenerator) -> String:
	return season.event_name_keys[rng.randi_range(0, season.event_name_keys.size() - 1)]
