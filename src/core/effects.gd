class_name Effects
extends RefCounted
## Effect registry and aggregation. Every upgrade, exploit, badge and black-market item is a list
## of effect dictionaries ({"type": ..., params}) folded into one EffectTotals.
##
## New effect types are added here (schema + apply) together with tests.

## Parameter schema per effect type: param name -> "number", "rig", "rig_or_all" or "string".
const SCHEMA: Dictionary[String, Dictionary] = {
	"gen_mult": {"target": "rig", "factor": "number"},
	"global_mult": {"factor": "number"},
	"global_add": {"amount": "number"},
	"tap_add": {"amount": "number"},
	"tap_mult": {"factor": "number"},
	"tap_rate_pct": {"pct": "number"},
	"cost_mult": {"target": "rig_or_all", "factor": "number"},
	"offline_cap_hours": {"hours": "number"},
	"offline_efficiency": {"add": "number"},
	"event_interval_mult": {"factor": "number"},
	"event_reward_mult": {"factor": "number"},
	"overclock_power": {"add": "number"},
	"overclock_duration": {"seconds": "number"},
	"overclock_cooldown_mult": {"factor": "number"},
	"auto_buy": {"target": "rig"},
	"op_slots": {"add": "number"},
	"op_reward_mult": {"factor": "number"},
	"unlock": {"feature": "string"},
	"synergy": {"target": "rig", "source": "rig", "pct": "number"},
	"zd_gain_mult": {"factor": "number"},
}
## Params named "factor" must be strictly positive.
const POSITIVE_PARAMS: Array[String] = ["factor"]


## Folds a list of effect lists into fresh totals.
static func aggregate(effect_lists: Array[Array]) -> EffectTotals:
	var totals := EffectTotals.new()
	for effects: Array in effect_lists:
		for effect: Variant in effects:
			if typeof(effect) == TYPE_DICTIONARY:
				apply(totals, effect as Dictionary)
	return totals


## Applies one effect to `totals` in place. Unknown types are ignored (the validator rejects
## them before they can reach the game).
static func apply(totals: EffectTotals, effect: Dictionary) -> void:
	var type: String = str(effect.get("type", ""))
	match type:
		"gen_mult":
			var target: String = str(effect.get("target", ""))
			totals.gen_mult[target] = totals.gen_multiplier(target) * _num(effect, "factor", 1.0)
		"global_mult":
			totals.global_mult *= _num(effect, "factor", 1.0)
		"global_add":
			totals.global_add += _num(effect, "amount")
		"tap_add":
			totals.tap_add += _num(effect, "amount")
		"tap_mult":
			totals.tap_mult *= _num(effect, "factor", 1.0)
		"tap_rate_pct":
			totals.tap_rate_fraction += _num(effect, "pct") / 100.0
		"cost_mult":
			var cost_target: String = str(effect.get("target", ""))
			var factor: float = _num(effect, "factor", 1.0)
			if cost_target == "all":
				totals.cost_mult_all *= factor
			else:
				totals.cost_mult[cost_target] = totals.cost_mult.get(cost_target, 1.0) * factor
		_:
			_apply_secondary(totals, type, effect)


## Returns one message per problem in `effect`. `rig_ids` lists valid rig ids.
static func validate(effect: Variant, rig_ids: Dictionary, where: String) -> PackedStringArray:
	var errors: PackedStringArray = []
	if typeof(effect) != TYPE_DICTIONARY:
		errors.append("%s: effect must be an object" % where)
		return errors
	var dict: Dictionary = effect
	var type: String = str(dict.get("type", ""))
	if not SCHEMA.has(type):
		errors.append("%s: unknown effect type '%s'" % [where, type])
		return errors
	var params: Dictionary = SCHEMA[type]
	for param: String in params:
		var kind: String = params[param]
		if not dict.has(param):
			errors.append("%s: effect '%s' is missing '%s'" % [where, type, param])
			continue
		var value: Variant = dict[param]
		match kind:
			"number":
				if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
					errors.append("%s: '%s.%s' must be a number" % [where, type, param])
				elif param in POSITIVE_PARAMS and float(value) <= 0.0:
					errors.append("%s: '%s.%s' must be > 0" % [where, type, param])
			"rig":
				if not rig_ids.has(str(value)):
					errors.append("%s: '%s.%s' unknown rig '%s'" % [where, type, param, value])
			"rig_or_all":
				if str(value) != "all" and not rig_ids.has(str(value)):
					errors.append("%s: '%s.%s' unknown rig '%s'" % [where, type, param, value])
			_:
				if typeof(value) != TYPE_STRING or str(value).is_empty():
					errors.append("%s: '%s.%s' must be a string" % [where, type, param])
	for key: Variant in dict:
		if str(key) != "type" and not params.has(str(key)):
			errors.append("%s: effect '%s' has unexpected key '%s'" % [where, type, key])
	return errors


static func _apply_secondary(totals: EffectTotals, type: String, effect: Dictionary) -> void:
	match type:
		"offline_cap_hours":
			totals.offline_cap_hours += _num(effect, "hours")
		"offline_efficiency":
			totals.offline_efficiency += _num(effect, "add")
		"event_interval_mult":
			totals.event_interval_mult *= _num(effect, "factor", 1.0)
		"event_reward_mult":
			totals.event_reward_mult *= _num(effect, "factor", 1.0)
		"overclock_power":
			totals.overclock_power += _num(effect, "add")
		"overclock_duration":
			totals.overclock_duration += _num(effect, "seconds")
		"overclock_cooldown_mult":
			totals.overclock_cooldown_mult *= _num(effect, "factor", 1.0)
		"auto_buy":
			totals.auto_buy[str(effect.get("target", ""))] = true
		"op_slots":
			totals.op_slots += int(_num(effect, "add"))
		"op_reward_mult":
			totals.op_reward_mult *= _num(effect, "factor", 1.0)
		"unlock":
			totals.unlocks[str(effect.get("feature", ""))] = true
		"zd_gain_mult":
			totals.zd_gain_mult *= _num(effect, "factor", 1.0)
		"synergy":
			var synergy: Dictionary = {
				"target": str(effect.get("target", "")),
				"source": str(effect.get("source", "")),
				"fraction": _num(effect, "pct") / 100.0,
			}
			totals.synergies.append(synergy)


static func _num(effect: Dictionary, key: String, fallback: float = 0.0) -> float:
	var value: Variant = effect.get(key, fallback)
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		return float(value)
	return fallback
