class_name OperationDef
extends RefCounted
## An Operation target (fictional corporation), parsed from data/operations.json (brief 4.9).

var id: String = ""
var name_key: String = ""
var desc_key: String = ""
## Lifetime hashes needed before this target can be chosen.
var unlock_lifetime_hashes: BigNum = BigNum.zero()
## Duration tiers: [{"duration_s", "cost_rate_seconds", "reward_credits", "loot_chance"}].
var tiers: Array[Dictionary] = []
