class_name Economy
extends RefCounted
## Rig cost formulas, bulk buying and milestones. Pure functions on BigNum.
##
## cost_one(owned)  = base_cost * growth^owned * cost_mult
## cost_k(owned, k) = base_cost * growth^owned * (growth^k - 1) / (growth - 1) * cost_mult
## max_affordable   = floor(log_g(budget * (g - 1) / (base_cost * g^owned * cost_mult) + 1))
## Cost multipliers scale the cost, never the player's budget.

## Buy mode meaning "as many as affordable".
const BUY_MAX: int = 0
## Corrections applied after the closed-form max_affordable to absorb float rounding.
const MAX_CORRECTION_STEPS: int = 4


## Price of the next single unit.
static func cost_one(gen: GeneratorDef, owned: int, cost_mult: float = 1.0) -> BigNum:
	return _first_cost(gen, owned, cost_mult)


## Price of `k` units bought starting from `owned`. k <= 0 costs zero.
static func cost_k(gen: GeneratorDef, owned: int, k: int, cost_mult: float = 1.0) -> BigNum:
	if k <= 0:
		return BigNum.zero()
	if k == 1:
		return _first_cost(gen, owned, cost_mult)
	var growth_k: BigNum = BigNum.from_float(gen.growth).pow_float(k)
	var series: BigNum = growth_k.sub(BigNum.one()).mul_float(1.0 / (gen.growth - 1.0))
	return _first_cost(gen, owned, cost_mult).mul(series)


## How many units `budget` buys, starting from `owned`.
static func max_affordable(
	gen: GeneratorDef, owned: int, budget: BigNum, cost_mult: float = 1.0
) -> int:
	var first: BigNum = _first_cost(gen, owned, cost_mult)
	if budget.lt(first):
		return 0
	var ratio: BigNum = budget.mul_float(gen.growth - 1.0).div(first)
	ratio.add_in_place(BigNum.one())
	var k: int = floori(ratio.log10() / (log(gen.growth) / log(10.0)))
	k = maxi(k, 1)
	for i: int in MAX_CORRECTION_STEPS:
		if cost_k(gen, owned, k + 1, cost_mult).le(budget):
			k += 1
		else:
			break
	for i: int in MAX_CORRECTION_STEPS:
		if k > 0 and cost_k(gen, owned, k, cost_mult).gt(budget):
			k -= 1
		else:
			break
	return k


## Units to buy for a buy mode (1, 10, 100, or BUY_MAX). MAX never returns less than 1, so
## the button can always show the next price.
static func quantity_for_mode(
	mode: int, gen: GeneratorDef, owned: int, budget: BigNum, cost_mult: float = 1.0
) -> int:
	if mode != BUY_MAX:
		return maxi(mode, 1)
	return maxi(max_affordable(gen, owned, budget, cost_mult), 1)


## Number of milestones reached at `owned`.
static func milestones_reached(gen: GeneratorDef, owned: int) -> int:
	var count: int = 0
	for milestone: int in gen.milestones:
		if owned >= milestone:
			count += 1
	return count


## Production multiplier from milestones: factor^(milestones reached).
static func milestone_multiplier(gen: GeneratorDef, owned: int, factor: float) -> float:
	return pow(factor, milestones_reached(gen, owned))


## Next milestone owned count above `owned`, or -1 when all are reached.
static func next_milestone(gen: GeneratorDef, owned: int) -> int:
	for milestone: int in gen.milestones:
		if owned < milestone:
			return milestone
	return -1


## Previous milestone (0 when none reached), for progress bars.
static func previous_milestone(gen: GeneratorDef, owned: int) -> int:
	var previous: int = 0
	for milestone: int in gen.milestones:
		if owned >= milestone:
			previous = milestone
	return previous


## Progress (0..1) from the previous milestone to the next one; 1 when none are left.
static func milestone_progress(gen: GeneratorDef, owned: int) -> float:
	var next: int = next_milestone(gen, owned)
	if next < 0:
		return 1.0
	var previous: int = previous_milestone(gen, owned)
	return clampf(float(owned - previous) / float(next - previous), 0.0, 1.0)


static func _first_cost(gen: GeneratorDef, owned: int, cost_mult: float) -> BigNum:
	var growth_n: BigNum = BigNum.from_float(gen.growth).pow_float(owned)
	return gen.base_cost.mul(growth_n).mul_float(cost_mult)
