class_name Operations
extends RefCounted
## Operations (brief 4.9): timed jobs against fictional targets that pay Credits.
##
## A running operation is a slot in GameState.operations:
## {"target", "tier", "started_at_unix", "ends_at_unix", "announced"}.
## Operations run on wall-clock time, so they keep going while the app is closed. A finished
## operation waits for a manual collect. Time is always passed in (`now_unix`); randomness comes
## from an injected RandomNumberGenerator.

## `start_error` results.
const OK: int = 0
const ERR_LOCKED: int = 1
const ERR_UNKNOWN: int = 2
const ERR_NO_SLOT: int = 3
const ERR_TOO_EXPENSIVE: int = 4


## True once Operations are unlocked (lifetime hashes threshold).
static func is_unlocked(state: GameState, content: ContentDB) -> bool:
	return state.lifetime_hashes.ge(content.balance.get_big("operations.unlock_lifetime_hashes"))


## Number of slots: base + `op_slots` effects, clamped to [1, max_slots].
static func slot_count(sim: Simulation) -> int:
	var balance: Balance = sim.content.balance
	var base: int = int(balance.get_float("operations.base_slots", 1.0))
	var most: int = int(balance.get_float("operations.max_slots", 4.0))
	return clampi(base + sim.totals().op_slots, 1, most)


## True when `target` can be chosen (its lifetime-hashes threshold is reached).
static func target_unlocked(state: GameState, target: OperationDef) -> bool:
	return state.lifetime_hashes.ge(target.unlock_lifetime_hashes)


## Hash cost to start `target_id` at `tier`: current idle rate (at least `min_cost_rate`)
## times the tier's `cost_rate_seconds`.
static func cost(sim: Simulation, target_id: String, tier: int) -> BigNum:
	var target: OperationDef = sim.content.operation(target_id)
	if target == null or tier < 0 or tier >= target.tiers.size():
		return BigNum.zero()
	var floor_rate := BigNum.from_float(sim.content.balance.get_float("operations.min_cost_rate"))
	var rate: BigNum = sim.idle_rate()
	if rate.lt(floor_rate):
		rate = floor_rate
	return rate.mul_float(float(target.tiers[tier].get("cost_rate_seconds", 0.0)))


## Credits paid by `target_id` at `tier`, scaled by `op_reward_mult` (at least 1).
static func reward(sim: Simulation, target_id: String, tier: int) -> int:
	var target: OperationDef = sim.content.operation(target_id)
	if target == null or tier < 0 or tier >= target.tiers.size():
		return 0
	var base: float = float(target.tiers[tier].get("reward_credits", 0.0))
	return maxi(roundi(base * sim.totals().op_reward_mult), 1)


## Duration in seconds of `target_id` at `tier` (0 when unknown).
static func duration_s(content: ContentDB, target_id: String, tier: int) -> int:
	var target: OperationDef = content.operation(target_id)
	if target == null or tier < 0 or tier >= target.tiers.size():
		return 0
	return int(target.tiers[tier].get("duration_s", 0))


## Why `target_id` at `tier` cannot start now, or OK.
static func start_error(sim: Simulation, target_id: String, tier: int) -> int:
	var target: OperationDef = sim.content.operation(target_id)
	if target == null or tier < 0 or tier >= target.tiers.size():
		return ERR_UNKNOWN
	if not is_unlocked(sim.state, sim.content) or not target_unlocked(sim.state, target):
		return ERR_LOCKED
	if sim.state.operations.size() >= slot_count(sim):
		return ERR_NO_SLOT
	if sim.state.hashes.lt(cost(sim, target_id, tier)):
		return ERR_TOO_EXPENSIVE
	return OK


## Pays the cost and starts the operation. Returns false (and changes nothing) when it cannot.
static func start(sim: Simulation, target_id: String, tier: int, now_unix: int) -> bool:
	if start_error(sim, target_id, tier) != OK:
		return false
	sim.state.hashes.sub_in_place(cost(sim, target_id, tier))
	var slot: Dictionary = {
		"target": target_id,
		"tier": tier,
		"started_at_unix": now_unix,
		"ends_at_unix": now_unix + duration_s(sim.content, target_id, tier),
		"announced": false,
	}
	sim.state.operations.append(slot)
	return true


## True when the slot's end time has passed.
static func is_finished(slot: Dictionary, now_unix: int) -> bool:
	return now_unix >= int(slot.get("ends_at_unix", 0))


## Seconds left (0 when finished). A clock set backwards never shows more than the duration.
static func remaining_s(slot: Dictionary, now_unix: int) -> int:
	var started: int = int(slot.get("started_at_unix", 0))
	var ends: int = int(slot.get("ends_at_unix", 0))
	return clampi(ends - now_unix, 0, maxi(ends - started, 0))


## Progress in [0, 1].
static func progress(slot: Dictionary, now_unix: int) -> float:
	var started: int = int(slot.get("started_at_unix", 0))
	var total: int = int(slot.get("ends_at_unix", 0)) - started
	if total <= 0:
		return 1.0
	return 1.0 - float(remaining_s(slot, now_unix)) / float(total)


## Finished slots not yet announced: marks them announced and returns their indices.
static func take_newly_finished(state: GameState, now_unix: int) -> Array[int]:
	var found: Array[int] = []
	for i: int in state.operations.size():
		var slot: Dictionary = state.operations[i]
		if is_finished(slot, now_unix) and not bool(slot.get("announced", false)):
			slot["announced"] = true
			found.append(i)
	return found


## Finished operations waiting to be collected.
static func finished_count(state: GameState, now_unix: int) -> int:
	var count: int = 0
	for slot: Dictionary in state.operations:
		if is_finished(slot, now_unix):
			count += 1
	return count


## Operations that finished in (`from_unix`, `to_unix`] (welcome-back report).
static func finished_between(state: GameState, from_unix: int, to_unix: int) -> int:
	var count: int = 0
	for slot: Dictionary in state.operations:
		var ends: int = int(slot.get("ends_at_unix", 0))
		if ends > from_unix and ends <= to_unix:
			count += 1
	return count


## Collects the finished operation at `index`: pays Credits, counts it, and rolls the loot.
## Returns {} when there is nothing to collect, else {"credits": int, "fragment": bool,
## "theme": String (theme id unlocked by fragments, or "")}.
static func collect(
	sim: Simulation, index: int, now_unix: int, rng: RandomNumberGenerator
) -> Dictionary:
	var state: GameState = sim.state
	if index < 0 or index >= state.operations.size():
		return {}
	var slot: Dictionary = state.operations[index]
	if not is_finished(slot, now_unix):
		return {}
	var target_id: String = str(slot.get("target", ""))
	var tier: int = int(slot.get("tier", 0))
	var credits: int = reward(sim, target_id, tier)
	state.operations.remove_at(index)
	state.credits += credits
	state.operations_done += 1
	var result: Dictionary = {"credits": credits, "fragment": false, "theme": ""}
	var target: OperationDef = sim.content.operation(target_id)
	if target == null or BlackMarket.next_locked_theme(state, sim.content) == null:
		return result
	var chance: float = float(target.tiers[tier].get("loot_chance", 0.0))
	if rng.randf() < chance:
		result["fragment"] = true
		result["theme"] = BlackMarket.add_fragment(state, sim.content)
	return result


## Prestige: drops running operations (their progress resets, brief 4.11) and keeps finished
## ones so their Credits are not lost.
static func on_prestige(state: GameState, now_unix: int) -> void:
	for i: int in range(state.operations.size() - 1, -1, -1):
		if not is_finished(state.operations[i], now_unix):
			state.operations.remove_at(i)
