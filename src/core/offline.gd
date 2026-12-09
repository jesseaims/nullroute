class_name Offline
extends RefCounted
## Offline progress (closed form, no stepwise simulation in v1):
##   elapsed   = clamp(now - saved_at, 0, max_elapsed_days)   (clock moved back -> 0)
##   effective = min(elapsed, cap_hours * 3600)                (base cap 4 h + effects)
##   gain      = idle_rate * effective * efficiency            (base 50% + effects, max 100%)
## Temporary buffs and overclock are paused while closed: idle_rate excludes them and their
## timers are not advanced. Operations (Phase 5) will complete on wall-clock time separately.


## Computes offline progress for `elapsed_raw_s` seconds away. Returns a report dictionary:
## {elapsed_s, effective_s, capped, cap_hours, efficiency, gain (BigNum)}.
static func compute(
	elapsed_raw_s: float, idle_rate: BigNum, balance: Balance, totals: EffectTotals
) -> Dictionary:
	var max_elapsed: float = balance.get_float("offline.max_elapsed_days") * 86400.0
	var elapsed: float = clampf(elapsed_raw_s, 0.0, max_elapsed)
	var cap_hours: float = balance.get_float("offline.cap_hours") + totals.offline_cap_hours
	var efficiency: float = clampf(
		balance.get_float("offline.efficiency") + totals.offline_efficiency, 0.0, 1.0
	)
	var effective: float = minf(elapsed, cap_hours * 3600.0)
	return {
		"elapsed_s": elapsed,
		"effective_s": effective,
		"capped": elapsed > effective,
		"cap_hours": cap_hours,
		"efficiency": efficiency,
		"gain": idle_rate.mul_float(effective * efficiency),
	}


## Computes and applies offline progress to the simulation's state. Returns the report.
static func apply(sim: Simulation, elapsed_raw_s: float) -> Dictionary:
	var report: Dictionary = compute(
		elapsed_raw_s, sim.idle_rate(), sim.content.balance, sim.totals()
	)
	var gain: BigNum = report["gain"]
	var state: GameState = sim.state
	state.hashes.add_in_place(gain)
	state.run_hashes.add_in_place(gain)
	state.lifetime_hashes.add_in_place(gain)
	state.offline_hours_max = maxf(state.offline_hours_max, float(report["elapsed_s"]) / 3600.0)
	return report
