class_name ContentDB
extends RefCounted
## Game content loaded from data/*.json and validated. Immutable after loading.
##
## Use `load_from_dir` in the game and tools, `from_data` in tests. Always check `errors`.

const GENERATORS_FILE: String = "generators.json"
const UPGRADES_FILE: String = "upgrades.json"
const BALANCE_FILE: String = "balance.json"
const THEMES_FILE: String = "themes.json"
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
## One message per problem found while parsing or validating. Empty means valid.
var errors: PackedStringArray = []

var _generator_index: Dictionary[String, GeneratorDef] = {}
var _upgrade_index: Dictionary[String, UpgradeDef] = {}


## Loads and validates the JSON files in `dir_path`.
static func load_from_dir(dir_path: String) -> ContentDB:
	var read_errors: PackedStringArray = []
	var gens: Variant = _read_json(dir_path.path_join(GENERATORS_FILE), read_errors)
	var upgs: Variant = _read_json(dir_path.path_join(UPGRADES_FILE), read_errors)
	var bal: Variant = _read_json(dir_path.path_join(BALANCE_FILE), read_errors)
	var thm: Variant = _read_json(dir_path.path_join(THEMES_FILE), read_errors)
	var db: ContentDB = from_data(gens, upgs, bal, thm)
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


## True when no errors were found.
func is_valid() -> bool:
	return errors.is_empty()


## Rig definition by id, or null.
func generator(rig_id: String) -> GeneratorDef:
	return _generator_index.get(rig_id)


## Upgrade definition by id, or null.
func upgrade(upgrade_id: String) -> UpgradeDef:
	return _upgrade_index.get(upgrade_id)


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
	return keys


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
