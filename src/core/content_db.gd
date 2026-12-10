class_name ContentDB
extends RefCounted
## Game content loaded from data/*.json and validated. Immutable after loading.
##
## Use `load_from_dir` in the game and tools, `from_data` in tests. Always check `errors`.

const GENERATORS_FILE: String = "generators.json"
const UPGRADES_FILE: String = "upgrades.json"
const BALANCE_FILE: String = "balance.json"
const THEMES_FILE: String = "themes.json"
const ACHIEVEMENTS_FILE: String = "achievements.json"
const EXPLOITS_FILE: String = "exploits.json"
const EVENTS_FILE: String = "events.json"
const OPERATIONS_FILE: String = "operations.json"
const MARKET_FILE: String = "black_market.json"
const STORY_FILE: String = "story.json"
const SEASONS_FILE: String = "seasons.json"
## Market item fields only seasonal items have.
const SEASON_ITEM_KINDS: Array[String] = ["theme", "icon"]
## Days per month for date validation (February allows the 29th).
const DAYS_IN_MONTH: Array[int] = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
## Icon ids: lowercase letters, digits and underscores, starting with a letter.
const ICON_ID_REGEX: String = "^[a-z][a-z0-9_]*$"
## Every Operation target has this many duration tiers (5 min, 30 min, 2 h, 8 h).
const OPERATION_TIERS: int = 4
const EXPLOIT_BRANCHES: Array[String] = ["brute_force", "social", "persistence"]
## Exploit layers: the Exploit Tree (Zero-Days) and the Kernel modules (Kernel Fragments).
const LAYER_ZERO_DAY: String = "zero_day"
const LAYER_KERNEL: String = "kernel"
const KERNEL_BRANCHES: Array[String] = ["kernel"]
## Colors every theme must define (brief 8.4).
const THEME_COLORS: Array[String] = [
	"background", "panel", "border", "text", "dim", "accent", "warning", "danger", "info"
]
const DEFAULT_THEME: String = "phosphor"
const UPGRADE_CATEGORIES: Array[String] = ["generator", "tap", "global", "synergy"]
const CURRENCIES: Array[String] = ["hashes", "credits", "zero_days"]

var generators: Array[GeneratorDef] = []
var upgrades: Array[UpgradeDef] = []
var balance: Balance = Balance.new()
## Color themes by id: {"name_key": String, "colors": Dictionary[String, Color]}.
var themes: Dictionary[String, Dictionary] = {}
var achievements: Array[AchievementDef] = []
var exploits: Array[ExploitDef] = []
var events: EventsDef = EventsDef.new()
var operations: Array[OperationDef] = []
var market_items: Array[MarketItemDef] = []
var story: Array[StoryBeatDef] = []
var seasons: Array[SeasonDef] = []
## One message per problem found while parsing or validating. Empty means valid.
var errors: PackedStringArray = []

var _generator_index: Dictionary[String, GeneratorDef] = {}
var _upgrade_index: Dictionary[String, UpgradeDef] = {}
var _achievement_index: Dictionary[String, AchievementDef] = {}
var _exploit_index: Dictionary[String, ExploitDef] = {}
var _operation_index: Dictionary[String, OperationDef] = {}
var _market_index: Dictionary[String, MarketItemDef] = {}
var _season_index: Dictionary[String, SeasonDef] = {}


## Loads and validates the JSON files in `dir_path`.
static func load_from_dir(dir_path: String) -> ContentDB:
	var read_errors: PackedStringArray = []
	var gens: Variant = _read_json(dir_path.path_join(GENERATORS_FILE), read_errors)
	var upgs: Variant = _read_json(dir_path.path_join(UPGRADES_FILE), read_errors)
	var bal: Variant = _read_json(dir_path.path_join(BALANCE_FILE), read_errors)
	var thm: Variant = _read_json(dir_path.path_join(THEMES_FILE), read_errors)
	var db: ContentDB = from_data(gens, upgs, bal, thm)
	db.add_meta(
		_read_json(dir_path.path_join(ACHIEVEMENTS_FILE), read_errors),
		_read_json(dir_path.path_join(EXPLOITS_FILE), read_errors),
		_read_json(dir_path.path_join(EVENTS_FILE), read_errors)
	)
	db.add_economy(
		_read_json(dir_path.path_join(OPERATIONS_FILE), read_errors),
		_read_json(dir_path.path_join(MARKET_FILE), read_errors),
		_read_json(dir_path.path_join(STORY_FILE), read_errors),
		_read_json(dir_path.path_join(SEASONS_FILE), read_errors)
	)
	read_errors.append_array(db.errors)
	db.errors = read_errors
	return db


## Builds and validates content from already-parsed JSON values. Themes are optional here
## (tests); `load_from_dir` always passes them.
static func from_data(
	gens_raw: Variant, upgrades_raw: Variant, balance_raw: Variant, themes_raw: Variant = null
) -> ContentDB:
	var db := ContentDB.new()
	db._parse_balance(balance_raw)
	db._parse_generators(gens_raw)
	db._parse_upgrades(upgrades_raw)
	if themes_raw != null:
		db._parse_themes(themes_raw)
	return db


## Parses and validates the meta content (badges, Exploit Tree, intrusion events). Called by
## `load_from_dir`; tests call it after `from_data` when they need these systems.
func add_meta(achievements_raw: Variant, exploits_raw: Variant, events_raw: Variant) -> void:
	_parse_exploits(exploits_raw)
	_parse_achievements(achievements_raw)
	_parse_events(events_raw)


## Parses and validates Operations, the Black Market and story beats (Phase 5). Called by
## `load_from_dir`; tests call it after `from_data` (with themes) when they need these systems.
func add_economy(
	operations_raw: Variant, market_raw: Variant, story_raw: Variant, seasons_raw: Variant = []
) -> void:
	_parse_operations(operations_raw)
	# Seasons first: seasonal market items name them.
	_parse_seasons(seasons_raw)
	_parse_market(market_raw)
	_parse_story(story_raw)


## True when no errors were found.
func is_valid() -> bool:
	return errors.is_empty()


## Rig definition by id, or null.
func generator(rig_id: String) -> GeneratorDef:
	return _generator_index.get(rig_id)


## Upgrade definition by id, or null.
func upgrade(upgrade_id: String) -> UpgradeDef:
	return _upgrade_index.get(upgrade_id)


## Badge definition by id, or null.
func achievement(achievement_id: String) -> AchievementDef:
	return _achievement_index.get(achievement_id)


## Exploit Tree node by id, or null.
func exploit(exploit_id: String) -> ExploitDef:
	return _exploit_index.get(exploit_id)


## Exploit nodes of one layer, in file order.
func exploits_in(layer: String) -> Array[ExploitDef]:
	var result: Array[ExploitDef] = []
	for node: ExploitDef in exploits:
		if node.layer == layer:
			result.append(node)
	return result


## Branches (tree columns) of a layer.
static func branches_for(layer: String) -> Array[String]:
	return KERNEL_BRANCHES if layer == LAYER_KERNEL else EXPLOIT_BRANCHES


## Operation target by id, or null.
func operation(target_id: String) -> OperationDef:
	return _operation_index.get(target_id)


## Black Market item by id, or null.
func market_item(item_id: String) -> MarketItemDef:
	return _market_index.get(item_id)


## Season by id, or null.
func season(season_id: String) -> SeasonDef:
	return _season_index.get(season_id)


## Every translation key referenced by content.
func string_keys() -> PackedStringArray:
	var keys: PackedStringArray = []
	for gen: GeneratorDef in generators:
		keys.append(gen.name_key)
		keys.append(gen.desc_key)
	for upg: UpgradeDef in upgrades:
		keys.append(upg.name_key)
		keys.append(upg.desc_key)
	for theme_id: String in themes:
		keys.append(str(themes[theme_id]["name_key"]))
	for badge: AchievementDef in achievements:
		keys.append(badge.name_key)
		keys.append(badge.desc_key)
	for node: ExploitDef in exploits:
		keys.append(node.name_key)
		keys.append(node.desc_key)
	for kind: Dictionary in events.kinds:
		keys.append(str(kind.get("name_key", "")))
	for target: OperationDef in operations:
		keys.append(target.name_key)
		keys.append(target.desc_key)
	for item: MarketItemDef in market_items:
		keys.append(item.name_key)
		keys.append(item.desc_key)
	for beat: StoryBeatDef in story:
		keys.append(beat.key)
	for entry: SeasonDef in seasons:
		keys.append_array([entry.name_key, entry.desc_key, entry.token_key])
		keys.append_array(entry.event_name_keys)
	return keys


func _parse_seasons(raw: Variant) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("seasons.json: must be an array")
		return
	var list: Array = raw
	for i: int in list.size():
		var where: String = "seasons.json[%d]" % i
		if typeof(list[i]) != TYPE_DICTIONARY:
			errors.append("%s: must be an object" % where)
			continue
		var dict: Dictionary = list[i]
		var entry := SeasonDef.new()
		entry.id = _req_string(dict, "id", where)
		where = "%s ('%s')" % [where, entry.id]
		if _season_index.has(entry.id):
			errors.append("%s: duplicate id" % where)
			continue
		entry.name_key = _req_string(dict, "name_key", where)
		entry.desc_key = _req_string(dict, "desc_key", where)
		entry.token_key = _req_string(dict, "token_key", where)
		entry.start = _req_month_day(dict, "start", where)
		entry.end = _req_month_day(dict, "end", where)
		var names: Variant = dict.get("event_name_keys", [])
		if typeof(names) == TYPE_ARRAY:
			for key: Variant in names as Array:
				if typeof(key) == TYPE_STRING and not str(key).is_empty():
					entry.event_name_keys.append(str(key))
		if entry.event_name_keys.is_empty():
			errors.append("%s: 'event_name_keys' must list at least one key" % where)
		entry.tokens_min = int(_req_number(dict, "tokens_min", where))
		entry.tokens_max = int(_req_number(dict, "tokens_max", where))
		if entry.tokens_min < 1 or entry.tokens_max < entry.tokens_min:
			errors.append("%s: need 1 <= tokens_min <= tokens_max" % where)
		for other: SeasonDef in seasons:
			if _seasons_overlap(entry, other):
				errors.append("%s: overlaps season '%s'" % [where, other.id])
		seasons.append(entry)
		_season_index[entry.id] = entry


## [month, day] -> Vector2i, with the month and day checked.
func _req_month_day(dict: Dictionary, key: String, where: String) -> Vector2i:
	var value: Variant = dict.get(key)
	if typeof(value) == TYPE_ARRAY and (value as Array).size() == 2:
		var month: int = int((value as Array)[0])
		var day: int = int((value as Array)[1])
		if month >= 1 and month <= 12 and day >= 1 and day <= DAYS_IN_MONTH[month - 1]:
			return Vector2i(month, day)
	errors.append("%s: '%s' must be [month, day]" % [where, key])
	return Vector2i.ONE


## True when two seasons share at least one day (checked day by day over a leap year).
static func _seasons_overlap(a: SeasonDef, b: SeasonDef) -> bool:
	for month: int in range(1, 13):
		for day: int in range(1, DAYS_IN_MONTH[month - 1] + 1):
			if a.contains(month, day) and b.contains(month, day):
				return true
	return false


func _parse_operations(raw: Variant) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("operations.json: must be an array")
		return
	var list: Array = raw
	for i: int in list.size():
		var where: String = "operations.json[%d]" % i
		if typeof(list[i]) != TYPE_DICTIONARY:
			errors.append("%s: must be an object" % where)
			continue
		var dict: Dictionary = list[i]
		var target := OperationDef.new()
		target.id = _req_string(dict, "id", where)
		where = "%s ('%s')" % [where, target.id]
		if _operation_index.has(target.id):
			errors.append("%s: duplicate id" % where)
			continue
		target.name_key = _req_string(dict, "name_key", where)
		target.desc_key = _req_string(dict, "desc_key", where)
		target.unlock_lifetime_hashes = _req_big(dict, "unlock_lifetime_hashes", where)
		target.tiers = _req_object_list(dict, "tiers", where, true)
		if target.tiers.size() != OPERATION_TIERS:
			errors.append("%s: needs exactly %d tiers" % [where, OPERATION_TIERS])
		for tier: Dictionary in target.tiers:
			_check_operation_tier(tier, where)
		operations.append(target)
		_operation_index[target.id] = target


func _check_operation_tier(tier: Dictionary, where: String) -> void:
	for key: String in ["duration_s", "cost_rate_seconds", "reward_credits"]:
		if _req_number(tier, key, where + " tier") <= 0.0:
			errors.append("%s: tier '%s' must be > 0" % [where, key])
	var chance: float = _req_number(tier, "loot_chance", where + " tier")
	if chance < 0.0 or chance > 1.0:
		errors.append("%s: tier 'loot_chance' must be in [0, 1]" % where)


func _parse_market(raw: Variant) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("black_market.json: must be an array")
		return
	var list: Array = raw
	for i: int in list.size():
		var where: String = "black_market.json[%d]" % i
		if typeof(list[i]) != TYPE_DICTIONARY:
			errors.append("%s: must be an object" % where)
			continue
		var item: MarketItemDef = _parse_market_item(list[i] as Dictionary, where)
		if _market_index.has(item.id):
			errors.append("%s: duplicate id '%s'" % [where, item.id])
			continue
		market_items.append(item)
		_market_index[item.id] = item
	var ids: Dictionary = {"rig": _generator_index, "upgrade": _upgrade_index}
	for item: MarketItemDef in market_items:
		var where: String = "black_market.json ('%s')" % item.id
		for condition: Dictionary in item.requires:
			errors.append_array(Conditions.validate(condition, ids, where))
			if str(condition.get("type", "")) == "market_owned":
				if not _market_index.has(str(condition.get("id", ""))):
					errors.append("%s: unknown item '%s'" % [where, condition.get("id", "")])
		for effect: Dictionary in item.effects:
			errors.append_array(Effects.validate(effect, _generator_index, where))


func _parse_market_item(dict: Dictionary, where: String) -> MarketItemDef:
	var item := MarketItemDef.new()
	item.id = _req_string(dict, "id", where)
	where = "%s ('%s')" % [where, item.id]
	item.kind = _req_string(dict, "kind", where)
	if not item.kind in MarketItemDef.KINDS:
		errors.append("%s: unknown kind '%s'" % [where, item.kind])
	item.name_key = _req_string(dict, "name_key", where)
	item.desc_key = _req_string(dict, "desc_key", where)
	item.season = str(dict.get("season", ""))
	if item.season.is_empty():
		item.cost_credits = int(_req_number(dict, "cost_credits", where))
		if item.cost_credits < 1:
			errors.append("%s: 'cost_credits' must be >= 1" % where)
	else:
		if not _season_index.has(item.season):
			errors.append("%s: unknown season '%s'" % [where, item.season])
		if not item.kind in SEASON_ITEM_KINDS:
			errors.append("%s: a seasonal item must be one of %s" % [where, SEASON_ITEM_KINDS])
		item.cost_tokens = int(_req_number(dict, "cost_tokens", where))
		if item.cost_tokens < 1:
			errors.append("%s: 'cost_tokens' must be >= 1" % where)
	item.requires = _req_object_list(dict, "requires", where, false)
	item.effects = _req_object_list(dict, "effects", where, false)
	match item.kind:
		MarketItemDef.KIND_THEME:
			item.theme = _req_string(dict, "theme", where)
			if not themes.is_empty() and not themes.has(item.theme):
				errors.append("%s: unknown theme '%s'" % [where, item.theme])
		MarketItemDef.KIND_UPGRADE:
			if item.effects.is_empty():
				errors.append("%s: an upgrade item needs effects" % where)
		MarketItemDef.KIND_CONSUMABLE:
			item.grant_production_s = _req_number(dict, "grant_production_s", where)
			if item.grant_production_s <= 0.0:
				errors.append("%s: 'grant_production_s' must be > 0" % where)
		MarketItemDef.KIND_ICON:
			_parse_icon(item, dict.get("icon"), where)
	return item


## True when `text` is a valid icon id (ICON_ID_REGEX).
static func is_icon_id(text: String) -> bool:
	var pattern := RegEx.create_from_string(ICON_ID_REGEX)
	return pattern.search(text) != null


## Fills the icon fields of `item` from its "icon" object: {id, style, background, panel, accent}.
func _parse_icon(item: MarketItemDef, raw: Variant, where: String) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("%s: an icon item needs an 'icon' object" % where)
		return
	var dict: Dictionary = raw
	item.icon = str(dict.get("id", ""))
	# The id names files and Info.plist keys (tools/ci/add_alt_icons.sh).
	if not is_icon_id(item.icon):
		errors.append("%s: icon id '%s' must match %s" % [where, item.icon, ICON_ID_REGEX])
	for other: MarketItemDef in market_items:
		if other.kind == MarketItemDef.KIND_ICON and other.icon == item.icon:
			errors.append("%s: duplicate icon id '%s'" % [where, item.icon])
	item.icon_style = str(dict.get("style", MarketItemDef.ICON_STYLE_GLYPH))
	if not item.icon_style in MarketItemDef.ICON_STYLES:
		errors.append("%s: unknown icon style '%s'" % [where, item.icon_style])
	for color_name: String in MarketItemDef.ICON_COLORS:
		var hex: String = str(dict.get(color_name, ""))
		if not Color.html_is_valid(hex):
			errors.append("%s: icon color '%s' must be a hex color" % [where, color_name])
			continue
		item.icon_colors[color_name] = Color.html(hex)


func _parse_story(raw: Variant) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("story.json: must be an array")
		return
	var ids: Dictionary = {"rig": _generator_index, "upgrade": _upgrade_index}
	var seen: Dictionary = {}
	var list: Array = raw
	for i: int in list.size():
		var where: String = "story.json[%d]" % i
		if typeof(list[i]) != TYPE_DICTIONARY:
			errors.append("%s: must be an object" % where)
			continue
		var dict: Dictionary = list[i]
		var beat := StoryBeatDef.new()
		beat.id = _req_string(dict, "id", where)
		if seen.has(beat.id):
			errors.append("%s: duplicate id '%s'" % [where, beat.id])
			continue
		seen[beat.id] = true
		beat.key = _req_string(dict, "key", where)
		var condition: Variant = dict.get("condition")
		if typeof(condition) != TYPE_DICTIONARY:
			errors.append("%s: 'condition' must be an object" % where)
			continue
		beat.condition = condition
		errors.append_array(Conditions.validate(condition, ids, where))
		_check_exploit_ref(beat.condition, where)
		story.append(beat)


func _parse_achievements(raw: Variant) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("achievements.json: must be an array")
		return
	var ids: Dictionary = {"rig": _generator_index, "upgrade": _upgrade_index}
	var list: Array = raw
	for i: int in list.size():
		var where: String = "achievements.json[%d]" % i
		if typeof(list[i]) != TYPE_DICTIONARY:
			errors.append("%s: must be an object" % where)
			continue
		var dict: Dictionary = list[i]
		var badge := AchievementDef.new()
		badge.id = _req_string(dict, "id", where)
		where = "%s ('%s')" % [where, badge.id]
		if _achievement_index.has(badge.id):
			errors.append("%s: duplicate id" % where)
			continue
		badge.name_key = _req_string(dict, "name_key", where)
		badge.desc_key = _req_string(dict, "desc_key", where)
		badge.secret = bool(dict.get("secret", false))
		badge.bonus_pct = _req_number(dict, "bonus_pct", where)
		if badge.bonus_pct < 0.0:
			errors.append("%s: 'bonus_pct' must be >= 0" % where)
		var condition: Variant = dict.get("condition")
		if typeof(condition) != TYPE_DICTIONARY:
			errors.append("%s: 'condition' must be an object" % where)
		else:
			badge.condition = condition
			errors.append_array(Conditions.validate(condition, ids, where))
			_check_exploit_ref(badge.condition, where)
		achievements.append(badge)
		_achievement_index[badge.id] = badge


func _parse_exploits(raw: Variant) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("exploits.json: must be an array")
		return
	var list: Array = raw
	for i: int in list.size():
		var where: String = "exploits.json[%d]" % i
		if typeof(list[i]) != TYPE_DICTIONARY:
			errors.append("%s: must be an object" % where)
			continue
		var node: ExploitDef = _parse_exploit(list[i] as Dictionary, where)
		if _exploit_index.has(node.id):
			errors.append("%s: duplicate id '%s'" % [where, node.id])
			continue
		exploits.append(node)
		_exploit_index[node.id] = node
	var ids: Dictionary = {"rig": _generator_index, "upgrade": _upgrade_index}
	for node: ExploitDef in exploits:
		var where: String = "exploits.json ('%s')" % node.id
		for condition: Dictionary in node.requires:
			errors.append_array(Conditions.validate(condition, ids, where))
			_check_exploit_ref(condition, where)
			if condition.get("id") == node.id:
				errors.append("%s: requires itself" % where)
			var parent: ExploitDef = exploit(str(condition.get("id", "")))
			if parent != null and parent.layer != node.layer:
				errors.append("%s: requires '%s' from another layer" % [where, parent.id])
		for effect: Dictionary in node.effects:
			errors.append_array(Effects.validate(effect, _generator_index, where))


func _parse_exploit(dict: Dictionary, where: String) -> ExploitDef:
	var node := ExploitDef.new()
	node.id = _req_string(dict, "id", where)
	where = "%s ('%s')" % [where, node.id]
	node.layer = str(dict.get("layer", LAYER_ZERO_DAY))
	if not node.layer in [LAYER_ZERO_DAY, LAYER_KERNEL]:
		errors.append("%s: unknown layer '%s'" % [where, node.layer])
	node.branch = _req_string(dict, "branch", where)
	if not node.branch.is_empty() and not node.branch in branches_for(node.layer):
		errors.append("%s: unknown branch '%s'" % [where, node.branch])
	var pos: Variant = dict.get("pos")
	if typeof(pos) != TYPE_ARRAY or (pos as Array).size() != 2:
		errors.append("%s: 'pos' must be [column, row]" % where)
	else:
		node.pos = Vector2i(int((pos as Array)[0]), int((pos as Array)[1]))
	node.cost = int(_req_number(dict, "cost", where))
	if node.cost < 1:
		errors.append("%s: 'cost' must be >= 1" % where)
	node.name_key = _req_string(dict, "name_key", where)
	node.desc_key = _req_string(dict, "desc_key", where)
	node.requires = _req_object_list(dict, "requires", where, false)
	node.effects = _req_object_list(dict, "effects", where, true)
	return node


func _check_exploit_ref(condition: Dictionary, where: String) -> void:
	if str(condition.get("type", "")) != "exploit_owned":
		return
	if not _exploit_index.has(str(condition.get("id", ""))):
		errors.append("%s: unknown exploit '%s'" % [where, condition.get("id", "")])


func _parse_events(raw: Variant) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("events.json: must be an object")
		return
	var dict: Dictionary = raw
	var where: String = "events.json"
	events.first_delay_s = _req_number(dict, "first_delay_s", where)
	events.interval_min_s = _req_number(dict, "interval_min_s", where)
	events.interval_max_s = _req_number(dict, "interval_max_s", where)
	events.lifetime_s = _req_number(dict, "lifetime_s", where)
	if events.interval_min_s <= 0.0 or events.interval_max_s < events.interval_min_s:
		errors.append("%s: need 0 < interval_min_s <= interval_max_s" % where)
	if events.lifetime_s <= 0.0 or events.first_delay_s <= 0.0:
		errors.append("%s: 'lifetime_s' and 'first_delay_s' must be > 0" % where)
	events.kinds = _req_object_list(dict, "kinds", where, true)
	for kind: Dictionary in events.kinds:
		_req_string(kind, "id", where + " kinds")
		_req_string(kind, "name_key", where + " kinds")
	events.rewards = _req_object_list(dict, "rewards", where, true)
	var total: float = 0.0
	for entry: Dictionary in events.rewards:
		var reward_id: String = str(entry.get("id", ""))
		if not reward_id in EventsDef.REWARD_IDS:
			errors.append("%s: unknown reward '%s'" % [where, reward_id])
		var weight: float = _req_number(entry, "weight", "%s reward '%s'" % [where, reward_id])
		if weight < 0.0:
			errors.append("%s: reward '%s' weight must be >= 0" % [where, reward_id])
		total += weight
	if total <= 0.0:
		errors.append("%s: reward weights must add up to more than 0" % where)


func _parse_themes(raw: Variant) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("themes.json: must be an array")
		return
	var list: Array = raw
	for i: int in list.size():
		var where: String = "themes.json[%d]" % i
		if typeof(list[i]) != TYPE_DICTIONARY:
			errors.append("%s: must be an object" % where)
			continue
		var entry: Dictionary = list[i]
		var theme_id: String = str(entry.get("id", ""))
		if theme_id.is_empty() or themes.has(theme_id):
			errors.append("%s: missing or duplicate id '%s'" % [where, theme_id])
			continue
		var raw_colors: Variant = entry.get("colors", {})
		if typeof(raw_colors) != TYPE_DICTIONARY:
			errors.append("%s: 'colors' must be an object" % where)
			continue
		var colors: Dictionary[String, Color] = {}
		for color_name: String in THEME_COLORS:
			var hex: String = str((raw_colors as Dictionary).get(color_name, ""))
			if not Color.html_is_valid(hex):
				errors.append("%s: color '%s' must be a hex color" % [where, color_name])
				continue
			colors[color_name] = Color.html(hex)
		themes[theme_id] = {"name_key": str(entry.get("name_key", "")), "colors": colors}
	if not themes.has(DEFAULT_THEME):
		errors.append("themes.json: the default theme '%s' is missing" % DEFAULT_THEME)


func _parse_balance(raw: Variant) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		errors.append("balance.json: must be an object")
		return
	balance = Balance.new(raw as Dictionary)
	errors.append_array(balance.validate())


func _parse_generators(raw: Variant) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("generators.json: must be an array")
		return
	var list: Array = raw
	for i: int in list.size():
		var where: String = "generators.json[%d]" % i
		if typeof(list[i]) != TYPE_DICTIONARY:
			errors.append("%s: must be an object" % where)
			continue
		var gen: GeneratorDef = _parse_generator(list[i] as Dictionary, where)
		if _generator_index.has(gen.id):
			errors.append("%s: duplicate id '%s'" % [where, gen.id])
			continue
		generators.append(gen)
		_generator_index[gen.id] = gen
	generators.sort_custom(func(a: GeneratorDef, b: GeneratorDef) -> bool: return a.tier < b.tier)
	for i: int in range(1, generators.size()):
		var prev: GeneratorDef = generators[i - 1]
		var cur: GeneratorDef = generators[i]
		if cur.tier == prev.tier:
			errors.append("generators.json: tier %d used twice" % cur.tier)
		if not cur.base_cost.gt(prev.base_cost):
			errors.append("generators.json: '%s' must cost more than '%s'" % [cur.id, prev.id])
		if not cur.base_prod.gt(prev.base_prod):
			errors.append("generators.json: '%s' must produce more than '%s'" % [cur.id, prev.id])


func _parse_generator(dict: Dictionary, where: String) -> GeneratorDef:
	var gen := GeneratorDef.new()
	gen.id = _req_string(dict, "id", where)
	where = "%s ('%s')" % [where, gen.id]
	gen.tier = int(_req_number(dict, "tier", where))
	gen.name_key = _req_string(dict, "name_key", where)
	gen.desc_key = _req_string(dict, "desc_key", where)
	gen.glyph = _req_string(dict, "glyph", where)
	gen.base_cost = _req_big(dict, "base_cost", where)
	gen.base_prod = _req_big(dict, "base_prod", where)
	gen.growth = _req_number(dict, "growth", where)
	if gen.growth <= 1.0:
		errors.append("%s: 'growth' must be > 1" % where)
	var milestones: Variant = dict.get("milestones", [])
	if typeof(milestones) != TYPE_ARRAY:
		errors.append("%s: 'milestones' must be an array" % where)
	else:
		var previous: int = 0
		for value: Variant in milestones as Array:
			var m: int = int(value) if typeof(value) in [TYPE_INT, TYPE_FLOAT] else -1
			if m <= previous:
				errors.append("%s: milestones must be increasing positive integers" % where)
				break
			gen.milestones.append(m)
			previous = m
	return gen


func _parse_upgrades(raw: Variant) -> void:
	if typeof(raw) != TYPE_ARRAY:
		errors.append("upgrades.json: must be an array")
		return
	var list: Array = raw
	var parsed: Array[UpgradeDef] = []
	for i: int in list.size():
		var where: String = "upgrades.json[%d]" % i
		if typeof(list[i]) != TYPE_DICTIONARY:
			errors.append("%s: must be an object" % where)
			continue
		var upg: UpgradeDef = _parse_upgrade(list[i] as Dictionary, where)
		if _upgrade_index.has(upg.id):
			errors.append("%s: duplicate id '%s'" % [where, upg.id])
			continue
		parsed.append(upg)
		_upgrade_index[upg.id] = upg
	upgrades = parsed
	# References are checked once every id is known.
	var ids: Dictionary = {"rig": _generator_index, "upgrade": _upgrade_index}
	for upg: UpgradeDef in upgrades:
		var where: String = "upgrades.json ('%s')" % upg.id
		for condition: Dictionary in upg.requires:
			errors.append_array(Conditions.validate(condition, ids, where))
			if str(condition.get("type")) == "upgrade_owned" and condition.get("id") == upg.id:
				errors.append("%s: requires itself" % where)
		for effect: Dictionary in upg.effects:
			errors.append_array(Effects.validate(effect, _generator_index, where))


func _parse_upgrade(dict: Dictionary, where: String) -> UpgradeDef:
	var upg := UpgradeDef.new()
	upg.id = _req_string(dict, "id", where)
	where = "%s ('%s')" % [where, upg.id]
	upg.category = _req_string(dict, "category", where)
	if not upg.category.is_empty() and not upg.category in UPGRADE_CATEGORIES:
		errors.append("%s: unknown category '%s'" % [where, upg.category])
	upg.name_key = _req_string(dict, "name_key", where)
	upg.desc_key = _req_string(dict, "desc_key", where)
	var cost: Variant = dict.get("cost")
	if typeof(cost) != TYPE_DICTIONARY:
		errors.append("%s: 'cost' must be an object" % where)
	else:
		var cost_dict: Dictionary = cost
		upg.cost_currency = str(cost_dict.get("currency", ""))
		if not upg.cost_currency in CURRENCIES:
			errors.append("%s: unknown currency '%s'" % [where, upg.cost_currency])
		upg.cost = _req_big(cost_dict, "amount", where)
	upg.requires = _req_object_list(dict, "requires", where, false)
	upg.effects = _req_object_list(dict, "effects", where, true)
	return upg


func _req_string(dict: Dictionary, key: String, where: String) -> String:
	var value: Variant = dict.get(key)
	if typeof(value) != TYPE_STRING or str(value).is_empty():
		errors.append("%s: '%s' must be a non-empty string" % [where, key])
		return ""
	return str(value)


func _req_number(dict: Dictionary, key: String, where: String) -> float:
	var value: Variant = dict.get(key)
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		errors.append("%s: '%s' must be a number" % [where, key])
		return 0.0
	return float(value)


func _req_big(dict: Dictionary, key: String, where: String) -> BigNum:
	var value: Variant = dict.get(key)
	if typeof(value) != TYPE_STRING or not BigNum.is_valid_string(str(value)):
		errors.append("%s: '%s' must be a numeric string" % [where, key])
		return BigNum.zero()
	var big: BigNum = BigNum.from_string(str(value))
	if big.is_zero():
		errors.append("%s: '%s' must be > 0" % [where, key])
	return big


func _req_object_list(
	dict: Dictionary, key: String, where: String, non_empty: bool
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var value: Variant = dict.get(key, [])
	if typeof(value) != TYPE_ARRAY:
		errors.append("%s: '%s' must be an array" % [where, key])
		return result
	for item: Variant in value as Array:
		if typeof(item) != TYPE_DICTIONARY:
			errors.append("%s: '%s' entries must be objects" % [where, key])
			continue
		result.append(item as Dictionary)
	if non_empty and result.is_empty():
		errors.append("%s: '%s' must not be empty" % [where, key])
	return result


static func _read_json(path: String, read_errors: PackedStringArray) -> Variant:
	if not FileAccess.file_exists(path):
		read_errors.append("%s: file not found" % path)
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		read_errors.append("%s:%d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	return json.data
