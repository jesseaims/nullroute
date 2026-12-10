class_name EventDirector
extends RefCounted
## Intrusion events (brief 4.8). One event at a time; the countdown to the next one runs only
## while spawning is allowed (foreground, no modal, boot finished). The RNG is injected so tests
## are deterministic. The countdown lives in GameState (events_next_in_s); the active event is
## transient and simply disappears if the app is closed.

const BUFF_PRODUCTION: String = "production_frenzy"
const BUFF_TAP: String = "tap_frenzy"
## tick() results.
const NONE: String = ""
const SPAWNED: String = "spawned"
const EXPIRED: String = "expired"

var content: ContentDB
var rng: RandomNumberGenerator
## {"kind": id, "name_key", "remaining_s", "x", "y"} (x, y in [0, 1]); empty when none.
var active: Dictionary = {}


func _init(content_db: ContentDB, random: RandomNumberGenerator) -> void:
	content = content_db
	rng = random


## True while an event icon is on screen.
func has_active() -> bool:
	return not active.is_empty()


## Advances timers by `dt`. Returns SPAWNED, EXPIRED or NONE.
func tick(sim: Simulation, dt: float, can_spawn: bool) -> String:
	var state: GameState = sim.state
	var def: EventsDef = content.events
	if def.kinds.is_empty():
		return NONE
	if has_active():
		active["remaining_s"] = float(active["remaining_s"]) - dt
		if float(active["remaining_s"]) > 0.0:
			return NONE
		active = {}
		var streak: int = int(state.flags.get(SecretBadges.FLAG_MISSED_STREAK, 0)) + 1
		state.flags[SecretBadges.FLAG_MISSED_STREAK] = streak
		_schedule(sim)
		return EXPIRED
	if state.events_next_in_s < 0.0:
		state.events_next_in_s = def.first_delay_s * sim.totals().event_interval_mult
	if not can_spawn:
		return NONE
	state.events_next_in_s -= dt
	if state.events_next_in_s > 0.0:
		return NONE
	var kind: Dictionary = def.kinds[rng.randi_range(0, def.kinds.size() - 1)]
	var name_key: String = str(kind.get("name_key", ""))
	var season: SeasonDef = content.season(sim.season_id)
	if season != null:
		name_key = Seasons.event_name_key(season, rng)
	active = {
		"kind": str(kind.get("id", "")),
		"name_key": name_key,
		"remaining_s": def.lifetime_s,
		"x": rng.randf(),
		"y": rng.randf(),
	}
	state.events_seen += 1
	return SPAWNED


## Drops the active event without counting it as missed (e.g. prestige, state replaced).
func clear() -> void:
	active = {}


## Catches the active event and applies its reward. Returns a report
## {"reward": id, "amount": BigNum, "factor", "duration_s", "rig_id", "credits"} or {} when no
## event is active. While a season runs, the report also has "tokens" (granted on top).
func catch_event(sim: Simulation) -> Dictionary:
	if not has_active():
		return {}
	active = {}
	var state: GameState = sim.state
	state.events_caught += 1
	state.flags[SecretBadges.FLAG_MISSED_STREAK] = 0
	var report: Dictionary = apply_reward(sim, pick_reward())
	var season: SeasonDef = content.season(sim.season_id)
	if season != null:
		report["tokens"] = Seasons.award(state, season, rng)
	_schedule(sim)
	return report


## Reward id chosen by weight.
func pick_reward() -> String:
	var total: float = 0.0
	for entry: Dictionary in content.events.rewards:
		total += float(entry.get("weight", 0.0))
	var roll: float = rng.randf() * total
	for entry: Dictionary in content.events.rewards:
		roll -= float(entry.get("weight", 0.0))
		if roll < 0.0:
			return str(entry.get("id", ""))
	return EventsDef.REWARD_LUMP_SUM


## Applies the reward `reward_id` (falls back to a lump sum when it cannot apply).
func apply_reward(sim: Simulation, reward_id: String) -> Dictionary:
	var entry: Dictionary = content.events.reward(reward_id)
	var reward_mult: float = sim.totals().event_reward_mult
	match reward_id:
		EventsDef.REWARD_PRODUCTION_FRENZY, EventsDef.REWARD_TAP_FRENZY:
			var production: bool = reward_id == EventsDef.REWARD_PRODUCTION_FRENZY
			var buff_id: String = BUFF_PRODUCTION if production else BUFF_TAP
			var kind: String = Buff.KIND_PRODUCTION if production else Buff.KIND_TAP
			var factor: float = float(entry.get("factor", 1.0))
			var duration: float = float(entry.get("duration_s", 0.0)) * reward_mult
			_replace_buff(sim, Buff.new(buff_id, kind, factor, duration))
			return {"reward": reward_id, "factor": factor, "duration_s": duration}
		EventsDef.REWARD_FREE_RIG:
			var rig_id: String = _random_owned_rig(sim.state, int(entry.get("min_tier", 1)))
			if not rig_id.is_empty():
				sim.state.generators[rig_id] = sim.state.owned(rig_id) + 1
				sim.state.flags[SecretBadges.FLAG_JACKPOT] = true
				sim.mark_dirty()
				return {"reward": reward_id, "rig_id": rig_id}
		EventsDef.REWARD_DATA_CACHE:
			var needed: BigNum = content.balance.get_big("operations.unlock_lifetime_hashes")
			if sim.state.lifetime_hashes.ge(needed):
				var low: int = int(entry.get("min_credits", 1))
				var high: int = int(entry.get("max_credits", low))
				var credits: int = maxi(roundi(rng.randi_range(low, high) * reward_mult), 1)
				sim.state.credits += credits
				return {"reward": reward_id, "credits": credits}
	return _lump_sum(sim, reward_mult)


func _lump_sum(sim: Simulation, reward_mult: float) -> Dictionary:
	var entry: Dictionary = content.events.reward(EventsDef.REWARD_LUMP_SUM)
	var seconds: float = rng.randf_range(
		float(entry.get("min_s", 60.0)), float(entry.get("max_s", 60.0))
	)
	var amount: BigNum = sim.idle_rate().mul_float(seconds)
	var floor_amount: BigNum = sim.tap_value().mul_float(float(entry.get("min_taps", 0.0)))
	if amount.lt(floor_amount):
		amount = floor_amount
	amount.mul_float_in_place(reward_mult)
	var state: GameState = sim.state
	state.hashes.add_in_place(amount)
	state.run_hashes.add_in_place(amount)
	state.lifetime_hashes.add_in_place(amount)
	return {"reward": EventsDef.REWARD_LUMP_SUM, "amount": amount}


func _replace_buff(sim: Simulation, buff: Buff) -> void:
	var buffs: Array[Buff] = sim.state.buffs
	for i: int in range(buffs.size() - 1, -1, -1):
		if buffs[i].id == buff.id:
			buffs.remove_at(i)
	sim.add_buff(buff)


func _random_owned_rig(state: GameState, min_tier: int) -> String:
	var candidates: Array[String] = []
	for gen: GeneratorDef in content.generators:
		if gen.tier >= min_tier and state.owned(gen.id) > 0:
			candidates.append(gen.id)
	if candidates.is_empty():
		return ""
	return candidates[rng.randi_range(0, candidates.size() - 1)]


func _schedule(sim: Simulation) -> void:
	var def: EventsDef = content.events
	var interval: float = rng.randf_range(def.interval_min_s, def.interval_max_s)
	sim.state.events_next_in_s = interval * sim.totals().event_interval_mult
