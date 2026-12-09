extends GutTest

var _db: ContentDB
var _alpha: GeneratorDef


func before_each() -> void:
	_db = TestContent.db()
	_alpha = _db.generator("alpha")


func _brute_cost(gen: GeneratorDef, owned: int, k: int, mult: float) -> float:
	var total: float = 0.0
	for i: int in k:
		total += gen.base_cost.to_float() * pow(gen.growth, owned + i) * mult
	return total


func _brute_max(gen: GeneratorDef, owned: int, budget: float, mult: float) -> int:
	var count: int = 0
	var spent: float = 0.0
	while true:
		var next: float = gen.base_cost.to_float() * pow(gen.growth, owned + count) * mult
		if spent + next > budget * (1.0 + 1e-12):
			return count
		spent += next
		count += 1
	return count


func test_cost_one() -> void:
	assert_almost_eq(Economy.cost_one(_alpha, 0).to_float(), 10.0, 1e-9)
	assert_almost_eq(Economy.cost_one(_alpha, 2).to_float(), 22.5, 1e-9)
	assert_almost_eq(Economy.cost_one(_alpha, 2, 0.5).to_float(), 11.25, 1e-9)


func test_cost_k_matches_brute_force() -> void:
	for owned: int in [0, 1, 7, 30]:
		for k: int in [1, 2, 10, 25]:
			for mult: float in [1.0, 0.95, 0.5]:
				var expected: float = _brute_cost(_alpha, owned, k, mult)
				var actual: float = Economy.cost_k(_alpha, owned, k, mult).to_float()
				assert_almost_eq(actual, expected, expected * 1e-9, "owned %d k %d" % [owned, k])


func test_cost_k_zero_quantity_is_free() -> void:
	assert_true(Economy.cost_k(_alpha, 5, 0).is_zero())


func test_max_affordable_matches_brute_force() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in 200:
		var owned: int = rng.randi_range(0, 40)
		var budget: float = pow(10.0, rng.randf_range(0.0, 9.0))
		var mult: float = [1.0, 0.9, 0.5][i % 3]
		var expected: int = _brute_max(_alpha, owned, budget, mult)
		var actual: int = Economy.max_affordable(_alpha, owned, BigNum.from_float(budget), mult)
		assert_eq(actual, expected, "owned %d budget %s" % [owned, budget])


func test_max_affordable_exact_budget() -> void:
	var exact: BigNum = Economy.cost_k(_alpha, 3, 5)
	assert_eq(Economy.max_affordable(_alpha, 3, exact), 5)


func test_max_affordable_huge_budget() -> void:
	var budget: BigNum = BigNum.from_string("1e300")
	var k: int = Economy.max_affordable(_alpha, 0, budget)
	assert_true(Economy.cost_k(_alpha, 0, k).le(budget))
	assert_true(Economy.cost_k(_alpha, 0, k + 1).gt(budget))


func test_quantity_for_mode() -> void:
	var budget: BigNum = BigNum.from_float(100.0)
	assert_eq(Economy.quantity_for_mode(1, _alpha, 0, budget), 1)
	assert_eq(Economy.quantity_for_mode(10, _alpha, 0, budget), 10)
	var max_k: int = Economy.max_affordable(_alpha, 0, budget)
	assert_eq(Economy.quantity_for_mode(Economy.BUY_MAX, _alpha, 0, budget), max_k)
	assert_eq(Economy.quantity_for_mode(Economy.BUY_MAX, _alpha, 0, BigNum.zero()), 1)


func test_milestones() -> void:
	assert_eq(Economy.milestones_reached(_alpha, 1), 0)
	assert_eq(Economy.milestones_reached(_alpha, 2), 1)
	assert_eq(Economy.milestones_reached(_alpha, 10), 2)
	assert_almost_eq(Economy.milestone_multiplier(_alpha, 4, 2.0), 4.0, 1e-12)
	assert_eq(Economy.next_milestone(_alpha, 0), 2)
	assert_eq(Economy.next_milestone(_alpha, 2), 4)
	assert_eq(Economy.next_milestone(_alpha, 4), -1)
	assert_eq(Economy.previous_milestone(_alpha, 3), 2)
	assert_eq(Economy.previous_milestone(_alpha, 1), 0)


func test_milestone_progress() -> void:
	# alpha milestones: [2, 4]
	assert_almost_eq(Economy.milestone_progress(_alpha, 0), 0.0, 1e-12)
	assert_almost_eq(Economy.milestone_progress(_alpha, 1), 0.5, 1e-12)
	assert_almost_eq(Economy.milestone_progress(_alpha, 3), 0.5, 1e-12)
	assert_almost_eq(Economy.milestone_progress(_alpha, 4), 1.0, 1e-12)
