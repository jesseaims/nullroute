class_name AutoBuy
extends RefCounted
## Cron jobs (auto_buy effects from the Exploit Tree). Every `auto_buy.interval_s` of active
## play each automated rig buys one unit if it costs at most `auto_buy.max_spend_fraction` of
## the current hashes, so manual purchases are never starved. Not applied offline (v1).


## Buys at most one unit of each automated rig. Returns the ids bought.
static func run(sim: Simulation) -> Array[String]:
	var bought: Array[String] = []
	var automated: Dictionary[String, bool] = sim.totals().auto_buy
	if automated.is_empty():
		return bought
	var fraction: float = sim.content.balance.get_float("auto_buy.max_spend_fraction")
	for gen: GeneratorDef in sim.content.generators:
		if not automated.has(gen.id):
			continue
		var budget: BigNum = sim.state.hashes.mul_float(fraction)
		if sim.generator_cost(gen.id, 1).le(budget) and sim.buy_generator(gen.id, 1):
			bought.append(gen.id)
	return bought
