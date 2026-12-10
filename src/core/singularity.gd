class_name Singularity
extends RefCounted
## "Singularity", prestige layer 2 (brief Phase 8):
##   available when zd_earned_cycle >= singularity.base_zd
##   kf_gain = floor(singularity.kf_scale * (zd_earned_cycle / singularity.base_zd) ^ exponent)
## Resets everything a Wipe & Reinstall resets, plus Zero-Days, the Exploit Tree and the cycle
## counter. Keeps Kernel Fragments, Kernel modules, credits, Black Market, badges, stats, flags.

## Set the first time a Singularity becomes available (shows the Kernel view).
const FLAG_EVER_READY: String = "singularity_ever_ready"
## Id of this layer in GameState.prestige_layers.
const LAYER_ID: String = "singularity"
const EPSILON: float = 1e-9


## Kernel Fragments a Singularity grants after earning `zd_earned` Zero-Days in the cycle.
static func kf_gain(zd_earned: int, balance: Balance) -> int:
	var base: float = balance.get_float("singularity.base_zd")
	if base <= 0.0 or zd_earned < base:
		return 0
	var exponent: float = balance.get_float("singularity.exponent")
	var scale: float = balance.get_float("singularity.kf_scale")
	return int(floorf(scale * pow(zd_earned / base, exponent) + EPSILON))


## Kernel Fragments a Singularity would grant now.
static func gain(sim: Simulation) -> int:
	return kf_gain(sim.state.zd_earned_cycle, sim.content.balance)


## True when a Singularity grants at least one Kernel Fragment.
static func can_perform(sim: Simulation) -> bool:
	return gain(sim) >= 1


## Zero-Days to earn in the cycle for the next Kernel Fragment (for the hint).
static func next_threshold(sim: Simulation) -> int:
	var balance: Balance = sim.content.balance
	var base: float = balance.get_float("singularity.base_zd")
	var scale: float = maxf(balance.get_float("singularity.kf_scale"), EPSILON)
	var exponent: float = maxf(balance.get_float("singularity.exponent"), EPSILON)
	var next: float = maxf(gain(sim) + 1, scale)
	return ceili(base * pow(next / scale, 1.0 / exponent) - EPSILON)


## Preview for the Kernel panel: {gain, kf_after, zd_earned, needed, next, bonus_pct_after,
## ops_lost}. `needed` is the cycle's Zero-Days for the first Kernel Fragment; `next` for one more;
## `bonus_pct_after` the unspent Kernel Fragment production bonus after the reset, in percent.
static func preview(sim: Simulation, now_unix: int = 0) -> Dictionary:
	var kf: int = gain(sim)
	var unit: float = sim.content.balance.get_float("production.kf_unit_bonus")
	var ops_lost: int = 0
	for slot: Dictionary in sim.state.operations:
		if not Operations.is_finished(slot, now_unix):
			ops_lost += 1
	return {
		"gain": kf,
		"kf_after": sim.state.kernel_fragments + kf,
		"zd_earned": sim.state.zd_earned_cycle,
		"needed": int(sim.content.balance.get_float("singularity.base_zd")),
		"next": next_threshold(sim),
		"bonus_pct_after": roundi((sim.state.kernel_fragments + kf) * unit * 100.0),
		"ops_lost": ops_lost,
	}


## Records that a Singularity has been available at least once. Call regularly; cheap.
static func update_ready(sim: Simulation) -> void:
	if not sim.state.flags.has(FLAG_EVER_READY) and can_perform(sim):
		sim.state.flags[FLAG_EVER_READY] = true


## True once the Kernel view should be shown (a Singularity was available or performed).
static func discovered(state: GameState) -> bool:
	return state.flags.has(FLAG_EVER_READY) or state.singularities > 0


## Saves written before layer 2 have no cycle counter (GameState.zd_earned_cycle < 0): count
## every Zero-Day earned so far (unspent plus the Exploit Tree nodes bought).
static func backfill_cycle(state: GameState, content: ContentDB) -> void:
	if state.zd_earned_cycle >= 0:
		return
	var earned: int = state.zero_days
	for exploit_id: String in state.exploits:
		var node: ExploitDef = content.exploit(exploit_id)
		if node != null:
			earned += node.cost
	state.zd_earned_cycle = earned


## Performs the Singularity. Returns the Kernel Fragments gained (0 and no change when not
## available).
static func perform(sim: Simulation, now_unix: int) -> int:
	var kf: int = gain(sim)
	if kf < 1:
		return 0
	var state: GameState = sim.state
	update_ready(sim)
	state.kernel_fragments += kf
	state.singularities += 1
	state.zero_days = 0
	state.zd_earned_cycle = 0
	state.exploits.clear()
	state.flags.erase(Prestige.FLAG_READY_AT)
	Prestige.count_layer(state, LAYER_ID)
	Prestige.reset_run(sim, now_unix)
	return kf
