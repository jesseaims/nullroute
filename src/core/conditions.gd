class_name Conditions
extends RefCounted
## Single evaluator for `requires` (upgrades, exploits) and `condition` (badges).
##
## A condition is {"type": ..., params}. `progress` returns 0..1 for progress bars and teasers.
## "custom" conditions call named predicates injected by the caller (secret badges, Phase 4).

## Parameter schema per condition type (same kinds as Effects.SCHEMA, plus "upgrade", "exploit").
const SCHEMA: Dictionary[String, Dictionary] = {
	"gen_owned": {"id": "rig", "min": "number"},
	"lifetime_hashes": {"min": "big"},
	"upgrade_owned": {"id": "upgrade"},
	"exploit_owned": {"id": "string"},
	"market_owned": {"id": "string"},
	"taps_total": {"min": "number"},
	"events_caught": {"min": "number"},
	"operations_done": {"min": "number"},
	"prestiges": {"min": "number"},
	"singularities": {"min": "number"},
	"kernel_owned": {"min": "number"},
	"playtime_s": {"min": "number"},
	"offline_hours_max": {"min": "number"},
	"custom": {"name": "string"},
}


## True when `condition` holds for `state`.
static func evaluate(
	condition: Dictionary, state: GameState, custom: Dictionary[String, Callable] = {}
) -> bool:
	return progress(condition, state, custom) >= 1.0


## True when every condition in `conditions` holds.
static func all_met(
	conditions: Array[Dictionary], state: GameState, custom: Dictionary[String, Callable] = {}
) -> bool:
	for condition: Dictionary in conditions:
		if not evaluate(condition, state, custom):
			return false
	return true


## Lowest progress among `conditions` (1.0 for an empty list).
static func min_progress(
	conditions: Array[Dictionary], state: GameState, custom: Dictionary[String, Callable] = {}
) -> float:
	var lowest: float = 1.0
	for condition: Dictionary in conditions:
		lowest = minf(lowest, progress(condition, state, custom))
	return lowest


## Progress toward `condition` in [0, 1]. Unknown types give 0.
static func progress(
	condition: Dictionary, state: GameState, custom: Dictionary[String, Callable] = {}
) -> float:
	var type: String = str(condition.get("type", ""))
	var target: float = _num(condition, "min")
	match type:
		"gen_owned":
			return _ratio(state.owned(str(condition.get("id", ""))), target)
		"lifetime_hashes":
			var needed: BigNum = BigNum.from_string(str(condition.get("min", "0")))
			if needed.is_zero() or state.lifetime_hashes.ge(needed):
				return 1.0
			return clampf(state.lifetime_hashes.div(needed).to_float(), 0.0, 1.0)
		"upgrade_owned":
			return 1.0 if state.upgrades.has(str(condition.get("id", ""))) else 0.0
		"exploit_owned":
			return 1.0 if state.owns_exploit(str(condition.get("id", ""))) else 0.0
		"market_owned":
			return 1.0 if state.market_items.has(str(condition.get("id", ""))) else 0.0
		"taps_total":
			return _ratio(state.taps_total, target)
		"events_caught":
			return _ratio(state.events_caught, target)
		"operations_done":
			return _ratio(state.operations_done, target)
		"prestiges":
			return _ratio(state.prestiges, target)
		"singularities":
			return _ratio(state.singularities, target)
		"kernel_owned":
			return _ratio(state.kernel_modules.size(), target)
		"playtime_s":
			return _ratio(state.playtime_s, target)
		"offline_hours_max":
			return _ratio(state.offline_hours_max, target)
		"custom":
			var predicate: Callable = custom.get(str(condition.get("name", "")), Callable())
			return 1.0 if predicate.is_valid() and bool(predicate.call(state)) else 0.0
	return 0.0


## Returns one message per problem. `ids` maps "rig"/"upgrade" to dictionaries of valid ids.
static func validate(condition: Variant, ids: Dictionary, where: String) -> PackedStringArray:
	var errors: PackedStringArray = []
	if typeof(condition) != TYPE_DICTIONARY:
		errors.append("%s: condition must be an object" % where)
		return errors
	var dict: Dictionary = condition
	var type: String = str(dict.get("type", ""))
	if not SCHEMA.has(type):
		errors.append("%s: unknown condition type '%s'" % [where, type])
		return errors
	var params: Dictionary = SCHEMA[type]
	for param: String in params:
		var kind: String = params[param]
		var value: Variant = dict.get(param)
		match kind:
			"number":
				var is_num: bool = typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT
				if not is_num or float(value) < 0.0:
					errors.append("%s: '%s.%s' must be a number >= 0" % [where, type, param])
			"big":
				if typeof(value) != TYPE_STRING or not BigNum.is_valid_string(str(value)):
					errors.append("%s: '%s.%s' must be a numeric string" % [where, type, param])
			"rig", "upgrade":
				var known: Dictionary = ids.get(kind, {})
				if not known.has(str(value)):
					errors.append("%s: '%s.%s' unknown %s '%s'" % [where, type, param, kind, value])
			_:
				if typeof(value) != TYPE_STRING or str(value).is_empty():
					errors.append("%s: '%s.%s' must be a string" % [where, type, param])
	return errors


static func _ratio(current: float, target: float) -> float:
	if target <= 0.0:
		return 1.0
	return clampf(current / target, 0.0, 1.0)


static func _num(condition: Dictionary, key: String) -> float:
	var value: Variant = condition.get(key, 0)
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		return float(value)
	return 0.0
