class_name EffectTotals
extends RefCounted
## Aggregated result of every active effect (see Effects). Plain data, cheap to copy.

## `unlock` feature: the Rigs tab starts in MAX buy mode (Exploit Tree ps_09).
const UNLOCK_BUY_MAX_DEFAULT: String = "buy_max_default"

## Per-rig production multipliers (gen_mult), keyed by rig id.
var gen_mult: Dictionary[String, float] = {}
var global_mult: float = 1.0
## Added to the additive production pool (global_add).
var global_add: float = 0.0
var tap_add: float = 0.0
var tap_mult: float = 1.0
## Fraction of the base rate added to each tap (tap_rate_pct / 100).
var tap_rate_fraction: float = 0.0
## Per-rig cost multipliers; "all" entries go to cost_mult_all.
var cost_mult: Dictionary[String, float] = {}
var cost_mult_all: float = 1.0
var offline_cap_hours: float = 0.0
var offline_efficiency: float = 0.0
var event_interval_mult: float = 1.0
var event_reward_mult: float = 1.0
var overclock_power: float = 0.0
var overclock_duration: float = 0.0
var overclock_cooldown_mult: float = 1.0
var auto_buy: Dictionary[String, bool] = {}
var op_slots: int = 0
var op_reward_mult: float = 1.0
var unlocks: Dictionary[String, bool] = {}
## Synergies: target rig gets +pct% production per owned unit of source rig.
var synergies: Array[Dictionary] = []
## Multiplies the Zero-Days a Wipe & Reinstall grants (Kernel modules).
var zd_gain_mult: float = 1.0


## Production multiplier for one rig from gen_mult effects (synergies excluded).
func gen_multiplier(rig_id: String) -> float:
	return gen_mult.get(rig_id, 1.0)


## Cost multiplier for one rig (specific and "all" combined).
func cost_multiplier(rig_id: String) -> float:
	return cost_mult_all * cost_mult.get(rig_id, 1.0)


## Independent copy (used to preview a purchase without touching the cache).
func duplicate_totals() -> EffectTotals:
	var copy := EffectTotals.new()
	copy.gen_mult = gen_mult.duplicate()
	copy.global_mult = global_mult
	copy.global_add = global_add
	copy.tap_add = tap_add
	copy.tap_mult = tap_mult
	copy.tap_rate_fraction = tap_rate_fraction
	copy.cost_mult = cost_mult.duplicate()
	copy.cost_mult_all = cost_mult_all
	copy.offline_cap_hours = offline_cap_hours
	copy.offline_efficiency = offline_efficiency
	copy.event_interval_mult = event_interval_mult
	copy.event_reward_mult = event_reward_mult
	copy.overclock_power = overclock_power
	copy.overclock_duration = overclock_duration
	copy.overclock_cooldown_mult = overclock_cooldown_mult
	copy.auto_buy = auto_buy.duplicate()
	copy.op_slots = op_slots
	copy.op_reward_mult = op_reward_mult
	copy.unlocks = unlocks.duplicate()
	copy.synergies = synergies.duplicate(true)
	copy.zd_gain_mult = zd_gain_mult
	return copy
