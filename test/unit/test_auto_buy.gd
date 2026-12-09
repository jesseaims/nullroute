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
