class_name Prestige
extends RefCounted
## "Wipe & Reinstall" (brief 4.11):
##   zd_gain = floor((run_hashes / prestige.base) ^ prestige.exponent)
## Resets the run (hashes, rigs, upgrades, buffs, overclock, event timer) and keeps everything
## else (credits, Zero-Days, exploits, badges, stats, flags, settings).

const FLAG_READY_AT: String = "prestige_ready_at_playtime_s"
const FLAG_EVER_READY: String = "prestige_ever_ready"
## Guards floor() against 2.9999999 from floating-point error.
const EPSILON: float = 1e-9


## Zero-Days a reset would grant for `run_hashes`.
static func zd_gain(run_hashes: BigNum, balance: Balance) -> int:
	if run_hashes.is_zero():
		return 0
	var base: BigNum = balance.get_big("prestige.base")
	var exponent: float = balance.get_float("prestige.exponent")
	var log_gain: float = (run_hashes.log10() - base.log10()) * exponent
	if log_gain < 0.0:
		return 0
	# Capped well below the int range: the game never gets near it.
	return int(floorf(pow(10.0, minf(log_gain, 15.0)) + EPSILON))


## True when a reset grants at least one Zero-Day.
static func can_prestige(sim: Simulation) -> bool:
	return zd_gain(sim.state.run_hashes, sim.content.balance) >= 1


## Run hashes needed for the next Zero-Day (for the "next ZD at" hint).
static func next_threshold(sim: Simulation) -> BigNum:
	var balance: Balance = sim.content.balance
	var next: int = zd_gain(sim.state.run_hashes, balance) + 1
	var exponent: float = balance.get_float("prestige.exponent")
	var base: BigNum = balance.get_big("prestige.base")
	return base.mul(BigNum.from_float(next).pow_float(1.0 / exponent))


## Preview for the confirm panel: {gain, zero_days_after, pool_now, pool_after, mult_change,
## ops_lost}. `pool_*` are the additive production pools (1 + bonuses); `mult_change` their ratio;
## `ops_lost` the running operations that prestige at `now_unix` would cancel.
static func preview(sim: Simulation, now_unix: int = 0) -> Dictionary:
	var gain: int = zd_gain(sim.state.run_hashes, sim.content.balance)
	var unit: float = sim.content.balance.get_float("production.zd_unit_bonus")
	var pool_now: float = 1.0 + sim.totals().global_add + sim.state.zero_days * unit
	var pool_after: float = pool_now + gain * unit
	var ops_lost: int = 0
	for slot: Dictionary in sim.state.operations:
		if not Operations.is_finished(slot, now_unix):
			ops_lost += 1
	return {
		"gain": gain,
		"zero_days_after": sim.state.zero_days + gain,
		"pool_now": pool_now,
		"pool_after": pool_after,
		"mult_change": pool_after / pool_now,
		"ops_lost": ops_lost,
	}


## Records the first moment of the run at which prestige became available (Panic Button badge,
## Exploits tab). Call regularly; cheap.
static func update_ready(sim: Simulation) -> void:
	var flags: Dictionary = sim.state.flags
	if flags.has(FLAG_READY_AT) or not can_prestige(sim):
		return
	flags[FLAG_READY_AT] = sim.state.playtime_s
	flags[FLAG_EVER_READY] = true


## Performs the reset. Returns the Zero-Days gained (0 and no change when not available).
static func perform(sim: Simulation, now_unix: int) -> int:
	var gain: int = zd_gain(sim.state.run_hashes, sim.content.balance)
	if gain < 1:
		return 0
	var state: GameState = sim.state
	update_ready(sim)
	var ready_for: float = state.playtime_s - float(state.flags.get(FLAG_READY_AT, 0.0))
	if ready_for <= sim.content.balance.get_float("prestige.panic_window_s"):
		state.flags[SecretBadges.FLAG_PANIC_BUTTON] = true
	state.flags.erase(FLAG_READY_AT)
	state.zero_days += gain
	state.prestiges += 1
	for layer: Dictionary in state.prestige_layers:
		if layer.get("id") == "zero_day":
			layer["count"] = int(layer.get("count", 0)) + 1
	state.hashes = BigNum.zero()
	state.run_hashes = BigNum.zero()
	state.run_taps = 0
	state.run_started_at_unix = now_unix
	state.generators.clear()
	state.revealed_generators.clear()
	state.upgrades.clear()
	state.buffs.clear()
	state.overclock_meter = 0.0
	state.overclock_cooldown_s = 0.0
	state.seconds_since_tap = 0.0
	state.events_next_in_s = -1.0
	Operations.on_prestige(state, now_unix)
	sim.mark_dirty()
	sim.refresh_reveals()
	return gain
