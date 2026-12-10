class_name GameState
extends RefCounted
## All mutable game data. Plain data only: logic lives in Simulation and friends.
## Serialization arrives with the save codec (Phase 2).

# Currencies.
var hashes: BigNum = BigNum.zero()
var credits: int = 0
var zero_days: int = 0
var kernel_fragments: int = 0
## Zero-Days earned by Wipe & Reinstall since the last Singularity (spent ones included).
## -1 only right after loading a save from before layer 2 (see Singularity.backfill_cycle).
var zd_earned_cycle: int = 0

# Current run (reset on prestige).
var run_hashes: BigNum = BigNum.zero()
var run_taps: int = 0
var run_started_at_unix: int = 0
## Owned count per rig id.
var generators: Dictionary[String, int] = {}
## Rigs shown in the list (revealed once hashes reached a fraction of their cost).
var revealed_generators: Dictionary[String, bool] = {}
var upgrades: Dictionary[String, bool] = {}
var buffs: Array[Buff] = []
var overclock_meter: float = 0.0
var overclock_cooldown_s: float = 0.0
var seconds_since_tap: float = 0.0

# Permanent progress.
## Exploit Tree nodes (cleared by a Singularity).
var exploits: Dictionary[String, bool] = {}
## Kernel modules (bought with Kernel Fragments; never reset).
var kernel_modules: Dictionary[String, bool] = {}
var achievements: Dictionary[String, bool] = {}
var prestige_layers: Array[Dictionary] = [{"id": "zero_day", "count": 0}]
var flags: Dictionary = {}

# Operations and Black Market (Phase 5).
## Operation slots in use: {target, tier, started_at_unix, ends_at_unix, announced}.
var operations: Array[Dictionary] = []
## Owned Black Market items by id (count; upgrades are 0 or 1).
var market_items: Dictionary[String, int] = {}
## Owned themes by id (the default theme is always owned).
var themes_owned: Dictionary[String, bool] = {}
## Theme in use; empty means the default theme.
var active_theme: String = ""
## Loot fragments towards the next locked theme.
var theme_fragments: int = 0
## Seasonal tokens by season id (Phase 8.5); kept across prestiges and seasons.
var season_tokens: Dictionary[String, int] = {}

# Stats.
var lifetime_hashes: BigNum = BigNum.zero()
var taps_total: int = 0
var events_seen: int = 0
var events_caught: int = 0
var events_next_in_s: float = -1.0
var operations_done: int = 0
var prestiges: int = 0
var singularities: int = 0
var playtime_s: float = 0.0
var offline_hours_max: float = 0.0


## Owned count of a rig (0 when never bought).
func owned(rig_id: String) -> int:
	return generators.get(rig_id, 0)


## True when an Exploit Tree node or a Kernel module is owned.
func owns_exploit(exploit_id: String) -> bool:
	return exploits.has(exploit_id) or kernel_modules.has(exploit_id)


## Remaining seconds of a buff by id, 0 when inactive.
func buff_remaining(buff_id: String) -> float:
	for buff: Buff in buffs:
		if buff.id == buff_id:
			return buff.remaining_s
	return 0.0
