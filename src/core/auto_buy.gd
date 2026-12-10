class_name AutoBuy
extends RefCounted
## Cron jobs (auto_buy effects). Every `auto_buy.interval_s` each automated rig buys one unit if
## it costs at most `auto_buy.max_spend_fraction` of the current hashes, so manual purchases are
## never starved. Online the game runs one round per interval; offline (`Offline.apply`) runs
## the rounds of each simulated step in one batch.


## Buys at most one unit of each automated rig. Returns the ids bought.
static func run(sim: Simulation) -> Array[String]:
	var bought: Array[String] = []
	bought.assign(run_batch(sim, 1).keys())
	return bought


## Runs `rounds` consecutive Cron job rounds with no production in between, as if `run` were
## called that many times, but pays for everything in one `Simulation.buy_generators` call.
## Returns {rig id: units bought}.
static func run_batch(sim: Simulation, rounds: int) -> Dictionary[String, int]:
	var counts: Dictionary[String, int] = {}
	var totals: EffectTotals = sim.totals()
	if totals.auto_buy.is_empty() or rounds <= 0:
		return counts
	var fraction: float = sim.content.balance.get_float("auto_buy.max_spend_fraction")
	var hashes: BigNum = sim.state.hashes.copy()
	var active: Array[GeneratorDef] = []
	var next_cost: Dictionary[String, BigNum] = {}
	for gen: GeneratorDef in sim.content.generators:
		if totals.auto_buy.has(gen.id):
			active.append(gen)
			next_cost[gen.id] = sim.generator_cost(gen.id, 1)
	# Rig costs depend on upgrades and exploits only, which do not change here; hashes only go
	# down, so a rig that cannot afford a unit drops out for the rest of the batch.
	for round_index: int in rounds:
		var still_buying: Array[GeneratorDef] = []
		for gen: GeneratorDef in active:
			var cost: BigNum = next_cost[gen.id]
			if cost.le(hashes.mul_float(fraction)):
				hashes.sub_in_place(cost)
				counts[gen.id] = counts.get(gen.id, 0) + 1
				next_cost[gen.id] = cost.mul_float(gen.growth)
				still_buying.append(gen)
		active = still_buying
		if active.is_empty():
			break
	return sim.buy_generators(counts)
