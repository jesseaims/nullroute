class_name UiFormat
extends RefCounted
## Presentation helpers: numbers and durations in the current language, translated console lines
## and upgrade texts. No game math here: values come from the core.


## Decimal separator of the current language.
static func separator() -> String:
	return NumberFormat.decimal_separator_for(TranslationServer.get_locale().substr(0, 2))


## A BigNum in short notation ("1.23M").
static func big(value: BigNum) -> String:
	return NumberFormat.format(value, NumberFormat.Mode.SHORT, separator())


## A rate ("1.23M/s").
static func rate(value: BigNum) -> String:
	return NumberFormat.format_rate(value, NumberFormat.Mode.SHORT, separator())


## A duration ("4:05", "1g 03h").
static func duration(seconds: float) -> String:
	return NumberFormat.format_duration(seconds, tr_text("UI_DAY_SUFFIX"))


## Translates `key` outside a Node.
static func tr_text(key: String) -> String:
	return String(TranslationServer.translate(key))


## Text of a console entry (see ConsoleLog). Argument rules: a name ending in "_key" is a
## translation key (placeholder without the suffix), BigNum values are formatted, a name ending
## in "_s" is a duration in seconds (placeholder without the suffix).
static func console_line(entry: Dictionary) -> String:
	var values: Dictionary = {}
	var args: Dictionary = entry.get("args", {})
	for name: String in args:
		var value: Variant = args[name]
		if name.ends_with("_key"):
			values[name.trim_suffix("_key")] = tr_text(str(value))
		elif value is BigNum:
			values[name] = big(value as BigNum)
		elif name.ends_with("_s"):
			values[name.trim_suffix("_s")] = duration(float(value))
		else:
			values[name] = str(value)
	return tr_text(str(entry.get("key", ""))).format(values)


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
