class_name Offline
extends RefCounted
## Offline progress:
##   elapsed   = clamp(now - saved_at, 0, max_elapsed_days)   (clock moved back -> 0)
##   effective = min(elapsed, cap_hours * 3600)                (base cap 4 h + effects)
##   gain      = idle_rate * effective * efficiency            (base 50% + effects, max 100%)
## Without Cron jobs the gain is the closed form above. With Cron jobs `apply` walks the
## effective time in steps of `offline.cron_step_s` (at most `offline.cron_max_steps` steps):
## each step earns idle_rate * step * efficiency, then the Cron jobs run the rounds that fit in
## the step (one per `auto_buy.interval_s`), so the rate grows while the app is closed.
## Temporary buffs and overclock are paused while closed: idle_rate excludes them and their
## timers are not advanced. Operations complete on wall-clock time separately.


## Computes offline progress for `elapsed_raw_s` seconds away. Returns a report dictionary:
## {elapsed_s, effective_s, capped, cap_hours, efficiency, gain (BigNum)}.
static func compute(
	elapsed_raw_s: float, idle_rate: BigNum, balance: Balance, totals: EffectTotals
) -> Dictionary:
	var max_elapsed: float = balance.get_float("offline.max_elapsed_days") * 86400.0
	var elapsed: float = clampf(elapsed_raw_s, 0.0, max_elapsed)
	var cap_hours: float = cap_s(balance, totals) / 3600.0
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


## Computes and applies offline progress to the simulation's state. Returns the report of
## `compute` plus `cron_bought` ({rig id: units} bought by Cron jobs) and `cron_units` (their
## total); with Cron jobs `gain` is the stepwise production, before what the rigs cost.
static func apply(sim: Simulation, elapsed_raw_s: float) -> Dictionary:
	var report: Dictionary = compute(
		elapsed_raw_s, sim.idle_rate(), sim.content.balance, sim.totals()
	)
	var bought: Dictionary[String, int] = {}
	if sim.totals().auto_buy.is_empty():
		_earn(sim.state, report["gain"])
	else:
		report["gain"] = _run_cron_steps(
			sim, float(report["effective_s"]), float(report["efficiency"]), bought
		)
	var units: int = 0
	for rig_id: String in bought:
		units += bought[rig_id]
	report["cron_bought"] = bought
	report["cron_units"] = units
	var state: GameState = sim.state
	state.offline_hours_max = maxf(state.offline_hours_max, float(report["elapsed_s"]) / 3600.0)
	return report


## Seconds of absence that still earn: the base cap plus offline_cap_hours effects.
static func cap_s(balance: Balance, totals: EffectTotals) -> float:
	return (balance.get_float("offline.cap_hours") + totals.offline_cap_hours) * 3600.0


## Step length used for `effective_s` of offline time with Cron jobs.
static func cron_step_s(effective_s: float, balance: Balance) -> float:
	var step: float = balance.get_float("offline.cron_step_s")
	var max_steps: float = balance.get_float("offline.cron_max_steps")
	return maxf(step, effective_s / max_steps)


static func _run_cron_steps(
	sim: Simulation, effective_s: float, efficiency: float, bought: Dictionary[String, int]
) -> BigNum:
	var balance: Balance = sim.content.balance
	var step: float = cron_step_s(effective_s, balance)
	var interval: float = balance.get_float("auto_buy.interval_s")
	var steps: int = ceili(effective_s / step)
	var gained: BigNum = BigNum.zero()
	for i: int in steps:
		var dt: float = minf(step, effective_s - step * i)
		var produced: BigNum = sim.idle_rate().mul_float(dt * efficiency)
		_earn(sim.state, produced)
		gained.add_in_place(produced)
		var rounds: int = maxi(1, floori(dt / interval))
		var counts: Dictionary[String, int] = AutoBuy.run_batch(sim, rounds)
		for rig_id: String in counts:
			bought[rig_id] = bought.get(rig_id, 0) + counts[rig_id]
	return gained


static func _earn(state: GameState, gain: BigNum) -> void:
	state.hashes.add_in_place(gain)
	state.run_hashes.add_in_place(gain)
	state.lifetime_hashes.add_in_place(gain)
