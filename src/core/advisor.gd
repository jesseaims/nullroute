class_name Advisor
extends RefCounted
## Read-only purchase hints for the UI (brief 8.3): payback times, the best-payback rig, the
## quick-buy suggestion and the "next goal" line. Never mutates the simulation.

const KIND_RIG: String = "rig"
const KIND_UPGRADE: String = "upgrade"


## Seconds of extra income needed to repay one more `rig_id`; INF when it adds nothing.
static func rig_payback_s(sim: Simulation, rig_id: String) -> float:
	var empty: Array[Dictionary] = []
	return _payback(sim.generator_cost(rig_id, 1), sim.preview_rate(empty, rig_id, 1), sim.rate())


## Seconds of extra income needed to repay `upgrade_id`; INF when it adds no production.
static func upgrade_payback_s(sim: Simulation, upgrade_id: String) -> float:
	var def: UpgradeDef = sim.content.upgrade(upgrade_id)
	if def == null:
		return INF
	return _payback(def.cost, sim.preview_rate(def.effects), sim.rate())


## The revealed rig with the lowest payback, or "" when none adds income.
static func best_payback_rig(sim: Simulation) -> String:
	var best_id: String = ""
	var best: float = INF
	for gen: GeneratorDef in sim.content.generators:
		if not sim.is_generator_revealed(gen.id):
			continue
		var payback: float = rig_payback_s(sim, gen.id)
		if payback < best:
			best = payback
			best_id = gen.id
	return best_id


## Best affordable purchase right now: {"kind", "id", "cost"}, or {} when nothing is affordable.
## Lowest payback wins; purchases that add no production (tap upgrades) come last, cheapest first.
static func quick_buy(sim: Simulation) -> Dictionary:
	var best: Dictionary = {}
	var best_payback: float = INF
	var best_cost: BigNum = null
	for gen: GeneratorDef in sim.content.generators:
		if not sim.is_generator_revealed(gen.id):
			continue
		var cost: BigNum = sim.generator_cost(gen.id, 1)
		if cost.gt(sim.state.hashes):
			continue
		var payback: float = rig_payback_s(sim, gen.id)
		if _better(payback, cost, best_payback, best_cost):
			best = {"kind": KIND_RIG, "id": gen.id, "cost": cost}
			best_payback = payback
			best_cost = cost
	for def: UpgradeDef in sim.content.upgrades:
		if not sim.can_buy_upgrade(def.id):
			continue
		var payback: float = upgrade_payback_s(sim, def.id)
		if _better(payback, def.cost, best_payback, best_cost):
			best = {"kind": KIND_UPGRADE, "id": def.id, "cost": def.cost}
			best_payback = payback
			best_cost = def.cost
	return best


## The next rig to aim for: the first rig (by tier) never bought. Returns {"kind", "id",
## "cost", "revealed", "eta_s"} (eta 0 when affordable, INF without income), or {} when every
## rig is owned.
static func next_goal(sim: Simulation) -> Dictionary:
	for gen: GeneratorDef in sim.content.generators:
		if sim.state.owned(gen.id) > 0:
			continue
		var cost: BigNum = sim.generator_cost(gen.id, 1)
		return {
			"kind": KIND_RIG,
			"id": gen.id,
			"cost": cost,
			"revealed": sim.is_generator_revealed(gen.id),
			"eta_s": eta_s(sim, cost),
		}
	return {}


## Upgrades the player can buy right now (the badge on the Upgrades tab).
static func affordable_upgrade_count(sim: Simulation) -> int:
	var count: int = 0
	for def: UpgradeDef in sim.content.upgrades:
		if sim.can_buy_upgrade(def.id):
			count += 1
	return count


## Seconds until `cost` is affordable at the current rate (0 when already affordable, INF
## without income).
static func eta_s(sim: Simulation, cost: BigNum) -> float:
	if sim.state.hashes.ge(cost):
		return 0.0
	var rate: BigNum = sim.rate()
	if rate.is_zero():
		return INF
	return cost.sub(sim.state.hashes).div(rate).to_float()


static func _payback(cost: BigNum, new_rate: BigNum, rate: BigNum) -> float:
	if new_rate.le(rate):
		return INF
	return cost.div(new_rate.sub(rate)).to_float()


static func _better(payback: float, cost: BigNum, best_payback: float, best_cost: BigNum) -> bool:
	if best_cost == null:
		return true
	if is_inf(payback) and is_inf(best_payback):
		return cost.lt(best_cost)
	return payback < best_payback
