class_name Balance
extends RefCounted
## Global tunables from data/balance.json, read by dotted path ("overclock.power").

## Every numeric tunable the core reads. The validator requires all of them.
const REQUIRED_NUMBERS: Array[String] = [
	"production.zd_unit_bonus",
	"production.milestone_factor",
	"tap.base_value",
	"tap.auto_tap_rate",
	"overclock.meter_max",
	"overclock.meter_per_tap",
	"overclock.decay_delay_s",
	"overclock.decay_per_s",
	"overclock.power",
	"overclock.duration_s",
	"overclock.cooldown_s",
	"generators.reveal_ratio",
	"upgrades.tease_ratio",
	"offline.cap_hours",
	"offline.efficiency",
	"offline.max_elapsed_days",
	"offline.cron_step_s",
	"offline.cron_max_steps",
	"prestige.exponent",
	"simulation.step_s",
	"simulation.max_catch_up_s",
	"save.autosave_interval_s",
	"ui.unlock_rigs_lifetime_hashes",
	"ui.unlock_upgrades_rigs_owned",
	"prestige.panic_window_s",
	"auto_buy.interval_s",
	"notifications.comeback_h",
	"notifications.min_delay_s",
	"notifications.merge_window_s",
	"auto_buy.max_spend_fraction",
	"seasons.production_mult",
	"secrets.ghost_streak",
	"ui.welcome_back_min_s",
	"features.backup_reminder_snooze_hours",
	"operations.base_slots",
	"operations.max_slots",
	"operations.min_cost_rate",
	"operations.fragments_per_theme",
]
## Tunables stored as BigNum strings.
const REQUIRED_BIG_NUMBERS: Array[String] = [
	"prestige.base",
	"operations.unlock_lifetime_hashes",
	"secrets.hoarder_run_hashes",
	"secrets.minimalist_run_hashes",
]

var _data: Dictionary = {}


func _init(data: Dictionary = {}) -> void:
	_data = data


## Raw value at a dotted path, or `fallback` when missing.
func get_value(path: String, fallback: Variant = null) -> Variant:
	var node: Variant = _data
	for part: String in path.split("."):
		if typeof(node) != TYPE_DICTIONARY:
			return fallback
		var dict: Dictionary = node
		if not dict.has(part):
			return fallback
		node = dict[part]
	return node


## Number at a dotted path (missing or non-numeric gives `fallback`).
func get_float(path: String, fallback: float = 0.0) -> float:
	var value: Variant = get_value(path)
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		return float(value)
	return fallback


## Boolean at a dotted path.
func get_bool(path: String, fallback: bool = false) -> bool:
	var value: Variant = get_value(path)
	return bool(value) if typeof(value) == TYPE_BOOL else fallback


## BigNum parsed from a string at a dotted path.
func get_big(path: String) -> BigNum:
	var value: Variant = get_value(path)
	return BigNum.from_string(str(value)) if typeof(value) == TYPE_STRING else BigNum.zero()


## Returns one message per missing or malformed tunable.
func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	for path: String in REQUIRED_NUMBERS:
		var value: Variant = get_value(path)
		if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
			errors.append("balance.json: '%s' must be a number" % path)
	for path: String in REQUIRED_BIG_NUMBERS:
		var value: Variant = get_value(path)
		if typeof(value) != TYPE_STRING or not BigNum.is_valid_string(str(value)):
			errors.append("balance.json: '%s' must be a numeric string" % path)
	return errors
