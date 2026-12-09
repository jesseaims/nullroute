class_name SecretBadges
extends RefCounted
## Predicates for the "custom" conditions of secret badges. They read GameState (and flags set
## by Prestige, EventDirector and GameService), never the clock or the scene tree.

const FLAG_OPENED_AT_4AM: String = "opened_at_4am"
const FLAG_PANIC_BUTTON: String = "panic_button"
const FLAG_JACKPOT: String = "jackpot"
const FLAG_MISSED_STREAK: String = "events_missed_streak"
## Local hour that counts as "4 AM" for the Sleepless badge.
const SLEEPLESS_HOUR: int = 4


## Registers every predicate on `sim.custom_conditions`.
static func register(sim: Simulation) -> void:
	var balance: Balance = sim.content.balance
	var content: ContentDB = sim.content
	sim.custom_conditions["opened_at_4am"] = func(state: GameState) -> bool:
		return bool(state.flags.get(FLAG_OPENED_AT_4AM, false))
	sim.custom_conditions["panic_button"] = func(state: GameState) -> bool:
		return bool(state.flags.get(FLAG_PANIC_BUTTON, false))
	sim.custom_conditions["jackpot"] = func(state: GameState) -> bool:
		return bool(state.flags.get(FLAG_JACKPOT, false))
	sim.custom_conditions["ghost_10"] = func(state: GameState) -> bool:
		var needed: int = int(balance.get_float("secrets.ghost_streak"))
		return int(state.flags.get(FLAG_MISSED_STREAK, 0)) >= needed
	sim.custom_conditions["no_upgrades_1e9"] = func(state: GameState) -> bool:
		var needed: BigNum = balance.get_big("secrets.hoarder_run_hashes")
		return state.upgrades.is_empty() and state.run_hashes.ge(needed)
	sim.custom_conditions["laptops_only_1e6"] = func(state: GameState) -> bool:
		return _only_first_rig(state, content, balance)
	sim.custom_conditions["full_throttle"] = func(state: GameState) -> bool:
		var overclock: bool = state.buff_remaining(Overclock.BUFF_ID) > 0.0
		return overclock and state.buff_remaining(EventDirector.BUFF_PRODUCTION) > 0.0


## Records the Sleepless flag when the app is opened at 4 AM local time.
static func record_open(state: GameState, local_hour: int) -> void:
	if local_hour == SLEEPLESS_HOUR:
		state.flags[FLAG_OPENED_AT_4AM] = true


static func _only_first_rig(state: GameState, content: ContentDB, balance: Balance) -> bool:
	if content.generators.is_empty():
		return false
	var first: String = content.generators[0].id
	for rig_id: String in state.generators:
		if rig_id != first and state.generators[rig_id] > 0:
			return false
	var needed: BigNum = balance.get_big("secrets.minimalist_run_hashes")
	return state.owned(first) > 0 and state.run_hashes.ge(needed)
