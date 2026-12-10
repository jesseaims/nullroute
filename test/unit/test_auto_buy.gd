extends GutTest

var _sim: Simulation


func before_each() -> void:
	_sim = Simulation.new(TestContent.meta_db(), GameState.new())


func test_nothing_without_the_effect() -> void:
	_sim.state.hashes = BigNum.from_float(1e6)
	assert_true(AutoBuy.run(_sim).is_empty())


func test_buys_one_unit_within_the_spend_fraction() -> void:
	_sim.state.zero_days = 1
	_sim.buy_exploit("x_auto")
	_sim.state.hashes = BigNum.from_float(39.0)
	assert_true(AutoBuy.run(_sim).is_empty(), "10 > 25% of 39")
	_sim.state.hashes = BigNum.from_float(40.0)
	assert_eq(AutoBuy.run(_sim), ["alpha"] as Array[String])
	assert_eq(_sim.state.owned("alpha"), 1)
	assert_almost_eq(_sim.state.hashes.to_float(), 30.0, 1e-9)
	assert_eq(_sim.state.owned("beta"), 0, "only automated rigs")


func _automated_sim(hashes: float) -> Simulation:
	var sim := Simulation.new(TestContent.meta_db(), GameState.new())
	sim.state.zero_days = 1
	sim.buy_exploit("x_auto")
	sim.state.hashes = BigNum.from_float(hashes)
	return sim


func test_batch_stops_when_the_next_unit_is_over_budget() -> void:
	var sim: Simulation = _automated_sim(40.0)
	var counts: Dictionary[String, int] = AutoBuy.run_batch(sim, 10)
	assert_eq(counts, {"alpha": 1} as Dictionary[String, int], "15 > 25% of the 30 left")
	assert_almost_eq(sim.state.hashes.to_float(), 30.0, 1e-9)


func test_batch_buys_at_most_one_unit_per_round() -> void:
	var sim: Simulation = _automated_sim(1e12)
	assert_eq(AutoBuy.run_batch(sim, 3), {"alpha": 3} as Dictionary[String, int])
	assert_eq(sim.state.owned("alpha"), 3)
	assert_true(AutoBuy.run_batch(sim, 0).is_empty())


func test_batch_matches_repeated_runs() -> void:
	var batch: Simulation = _automated_sim(5000.0)
	var single: Simulation = _automated_sim(5000.0)
	AutoBuy.run_batch(batch, 20)
	for i: int in 20:
		AutoBuy.run(single)
	assert_gt(batch.state.owned("alpha"), 1)
	assert_eq(batch.state.owned("alpha"), single.state.owned("alpha"))
	assert_true(batch.state.hashes.approx_eq(single.state.hashes))
