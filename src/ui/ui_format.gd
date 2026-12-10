class_name UiFormat
extends RefCounted
## Presentation helpers: numbers and durations in the current language, translated console lines
## and upgrade texts. No game math here: values come from the core.

## Short month names, January first (literal keys, so tools/validate_data.gd sees them).
const MONTH_KEYS: Array[String] = [
	"MONTH_SHORT_1",
	"MONTH_SHORT_2",
	"MONTH_SHORT_3",
	"MONTH_SHORT_4",
	"MONTH_SHORT_5",
	"MONTH_SHORT_6",
	"MONTH_SHORT_7",
	"MONTH_SHORT_8",
	"MONTH_SHORT_9",
	"MONTH_SHORT_10",
	"MONTH_SHORT_11",
	"MONTH_SHORT_12",
]

## Number notation chosen in Settings (main.gd keeps it in sync).
static var mode: NumberFormat.Mode = NumberFormat.Mode.SHORT


## Decimal separator of the current language.
static func separator() -> String:
	return NumberFormat.decimal_separator_for(TranslationServer.get_locale().substr(0, 2))


## A BigNum in short notation ("1.23M").
static func big(value: BigNum) -> String:
	return NumberFormat.format(value, mode, separator())


## A rate ("1.23M/s").
static func rate(value: BigNum) -> String:
	return NumberFormat.format_rate(value, mode, separator())


## A duration ("4:05", "1g 03h").
static func duration(seconds: float) -> String:
	return NumberFormat.format_duration(seconds, tr_text("UI_DAY_SUFFIX"))


## Translates `key` outside a Node.
## A calendar day as "Jan 6" / "6 gen" ([month, day] as in SeasonDef).
static func month_day(date: Vector2i) -> String:
	var month: String = tr_text(MONTH_KEYS[clampi(date.x, 1, 12) - 1])
	return tr_text("UI_DATE_MONTH_DAY").format({"month": month, "day": date.y})


static func tr_text(key: String) -> String:
	return String(TranslationServer.translate(key))


## Text of a console entry (see ConsoleLog). Argument rules: a name ending in "_key" is a
## translation key (placeholder without the suffix), BigNum values are formatted, a name ending
## in "_s" is a duration in seconds, a name ending in "_badge" is a badge id shown by its name
## (placeholders without the suffix).
static func console_line(entry: Dictionary) -> String:
	var values: Dictionary = {}
	var args: Dictionary = entry.get("args", {})
	for name: String in args:
		var value: Variant = args[name]
		if name.ends_with("_key"):
			values[name.trim_suffix("_key")] = tr_text(str(value))
		elif name.ends_with("_badge"):
			values[name.trim_suffix("_badge")] = _badge_name_by_id(str(value))
		elif value is BigNum:
			values[name] = big(value as BigNum)
		elif name.ends_with("_s"):
			values[name.trim_suffix("_s")] = duration(float(value))
		else:
			values[name] = str(value)
	return tr_text(str(entry.get("key", ""))).format(values)


## Name of a badge, with its template placeholders filled ("Burner Laptop x25").
static func badge_name(def: AchievementDef, content: ContentDB) -> String:
	return tr_text(def.name_key).format(badge_values(def, content))


## Description of a badge, with its template placeholders filled.
static func badge_description(def: AchievementDef, content: ContentDB) -> String:
	return tr_text(def.desc_key).format(badge_values(def, content))


## Placeholder values of a badge template: {rig}, {count}, {hours} from its condition.
static func badge_values(def: AchievementDef, content: ContentDB) -> Dictionary:
	var condition: Dictionary = def.condition
	var type: String = str(condition.get("type", ""))
	var values: Dictionary = {}
	var minimum: Variant = condition.get("min", 0)
	match type:
		"gen_owned":
			var gen: GeneratorDef = content.generator(str(condition.get("id", "")))
			values["rig"] = tr_text(gen.name_key) if gen != null else "?"
			values["count"] = str(int(minimum))
		"lifetime_hashes":
			values["count"] = big(BigNum.from_string(str(minimum)))
		"playtime_s":
			values["hours"] = str(roundi(float(minimum) / 3600.0))
		"offline_hours_max":
			values["hours"] = str(roundi(float(minimum)))
		_:
			values["count"] = big(BigNum.from_float(float(minimum)))
	return values


static func _badge_name_by_id(badge_id: String) -> String:
	var content: ContentDB = _content()
	var def: AchievementDef = content.achievement(badge_id) if content != null else null
	return badge_name(def, content) if def != null else badge_id


static func _content() -> ContentDB:
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	if loop == null or not loop.root.has_node("GameService"):
		return null
	return loop.root.get_node("GameService").get("content") as ContentDB


## Description of an upgrade, with {rig} filled from its first rig-targeted effect.
static func upgrade_description(def: UpgradeDef, content: ContentDB) -> String:
	var values: Dictionary = {}
	for effect: Dictionary in def.effects:
		var target: GeneratorDef = content.generator(str(effect.get("target", "")))
		if target != null:
			values["rig"] = tr_text(target.name_key)
			break
	return tr_text(def.desc_key).format(values)


## One line per requirement of an upgrade, with progress.
static func requirements(def: UpgradeDef, sim: Simulation) -> PackedStringArray:
	var lines: PackedStringArray = []
	for condition: Dictionary in def.requires:
		var rig: GeneratorDef = sim.content.generator(str(condition.get("id", "")))
		if str(condition.get("type", "")) == "gen_owned" and rig != null:
			var needed: int = int(condition.get("min", 0))
			var values: Dictionary = {
				"count": needed,
				"rig": tr_text(rig.name_key),
				"have": mini(sim.state.owned(rig.id), needed),
			}
			lines.append(tr_text("UI_REQ_GEN_OWNED").format(values))
		else:
			var pct: int = floori(Conditions.progress(condition, sim.state) * 100.0)
			lines.append(tr_text("UI_REQ_OTHER").format({"pct": pct}))
	return lines
