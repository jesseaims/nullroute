class_name EventsDef
extends RefCounted
## Intrusion event tuning, parsed from data/events.json (brief 4.8).

const REWARD_LUMP_SUM: String = "lump_sum"
const REWARD_PRODUCTION_FRENZY: String = "production_frenzy"
const REWARD_TAP_FRENZY: String = "tap_frenzy"
const REWARD_FREE_RIG: String = "free_rig"
const REWARD_DATA_CACHE: String = "data_cache"
const REWARD_IDS: Array[String] = [
	REWARD_LUMP_SUM, REWARD_PRODUCTION_FRENZY, REWARD_TAP_FRENZY, REWARD_FREE_RIG, REWARD_DATA_CACHE
]

var first_delay_s: float = 90.0
var interval_min_s: float = 180.0
var interval_max_s: float = 420.0
var lifetime_s: float = 12.0
## [{"id", "name_key"}]: what the event icon says.
var kinds: Array[Dictionary] = []
## [{"id", "weight", params...}], see REWARD_IDS.
var rewards: Array[Dictionary] = []


## Reward entry by id, or {}.
func reward(reward_id: String) -> Dictionary:
	for entry: Dictionary in rewards:
		if entry.get("id") == reward_id:
			return entry
	return {}
