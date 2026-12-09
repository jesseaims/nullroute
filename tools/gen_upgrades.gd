class_name UpgradeGenerator
extends SceneTree
## Regenerates the per-rig upgrades (category "generator") in data/upgrades.json.
##
## Usage: godot --headless -s tools/gen_upgrades.gd
## For each rig, 5 tiers unlock at owned counts TIER_OWNED and cost base_cost * TIER_COST_FACTORS;
## each doubles that rig's output. Hand-written upgrades (other categories) are kept as they are.
## Names live in i18n/strings.csv (UPG_<RIG>_T<n>_NAME); edit them there, not here.

const GENERATORS_PATH: String = "res://data/generators.json"
const UPGRADES_PATH: String = "res://data/upgrades.json"
const TIER_OWNED: Array[int] = [1, 10, 25, 50, 100]
const TIER_COST_FACTORS: Array[float] = [10.0, 50.0, 500.0, 5000.0, 50000.0]
const TIER_FACTOR: float = 2.0
const TIER_DESC_KEY: String = "UPG_GEN_TIER_DESC"


func _init() -> void:
	var gens: Variant = _read(GENERATORS_PATH)
	var upgrades: Variant = _read(UPGRADES_PATH)
	if typeof(gens) != TYPE_ARRAY or typeof(upgrades) != TYPE_ARRAY:
		printerr("gen_upgrades: cannot read generators.json or upgrades.json")
		quit(1)
		return
	var merged: Array = build_generator_upgrades(gens as Array)
	for entry: Variant in upgrades as Array:
		if (
			typeof(entry) == TYPE_DICTIONARY
			and (entry as Dictionary).get("category") != "generator"
		):
			merged.append(entry)
	var file: FileAccess = FileAccess.open(UPGRADES_PATH, FileAccess.WRITE)
	if file == null:
		printerr("gen_upgrades: cannot write %s" % UPGRADES_PATH)
		quit(1)
		return
	file.store_string(JSON.stringify(merged, "  ", false) + "\n")
	file.close()
	print("gen_upgrades: wrote %d upgrades" % merged.size())
	quit(0)


## Builds the per-rig upgrade entries from raw generator entries.
static func build_generator_upgrades(gens: Array) -> Array:
	var result: Array = []
	for raw: Variant in gens:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var gen: Dictionary = raw
		var rig_id: String = str(gen.get("id", ""))
		var base_cost: BigNum = BigNum.from_string(str(gen.get("base_cost", "0")))
		for tier: int in TIER_OWNED.size():
			var upgrade_id: String = "%s_t%d" % [rig_id, tier + 1]
			var cost: BigNum = base_cost.mul_float(TIER_COST_FACTORS[tier])
			var entry: Dictionary = {
				"id": upgrade_id,
				"category": "generator",
				"name_key": "UPG_%s_NAME" % upgrade_id.to_upper(),
				"desc_key": TIER_DESC_KEY,
				"cost": {"currency": "hashes", "amount": big_to_string(cost)},
				"requires": [{"type": "gen_owned", "id": rig_id, "min": TIER_OWNED[tier]}],
				"effects": [{"type": "gen_mult", "target": rig_id, "factor": TIER_FACTOR}],
			}
			result.append(entry)
	return result


## Compact numeric string ("1.5e2") that BigNum.from_string parses back exactly enough.
static func big_to_string(value: BigNum) -> String:
	if value.is_zero():
		return "0"
	var mantissa: String = String.num(value.mantissa, 6).rstrip("0").rstrip(".")
	return "%se%d" % [mantissa, value.exponent]


static func _read(path: String) -> Variant:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	return json.data
