extends GutTest

var _sim: Simulation


func before_each() -> void:
	_sim = Simulation.new(TestContent.meta_db(), GameState.new())
	SecretBadges.register(_sim)


func _holds(name: String) -> bool:
	return Conditions.evaluate({"type": "custom", "name": name}, _sim.state, _sim.custom_conditions)


func test_sleepless_only_at_4am() -> void:
	SecretBadges.record_open(_sim.state, 3)
	assert_false(_holds("opened_at_4am"))
	SecretBadges.record_open(_sim.state, 4)
	assert_true(_holds("opened_at_4am"))


func test_hoarder_needs_no_upgrades() -> void:
	_sim.state.run_hashes = BigNum.from_float(2e9)
	assert_true(_holds("no_upgrades_1e9"))
	_sim.state.upgrades["tap_plus2"] = true
	assert_false(_holds("no_upgrades_1e9"))


func test_minimalist_needs_only_the_first_rig() -> void:
	_sim.state.run_hashes = BigNum.from_float(2e6)
	assert_false(_holds("laptops_only_1e6"), "needs at least one first rig")
	_sim.state.generators["alpha"] = 3
	assert_true(_holds("laptops_only_1e6"))
	_sim.state.generators["beta"] = 1
	assert_false(_holds("laptops_only_1e6"))


func test_full_throttle_needs_overclock_and_frenzy() -> void:
	_sim.add_buff(Buff.new(Overclock.BUFF_ID, Buff.KIND_PRODUCTION, 3.0, 5.0))
	assert_false(_holds("full_throttle"))
	_sim.add_buff(Buff.new(EventDirector.BUFF_PRODUCTION, Buff.KIND_PRODUCTION, 7.0, 5.0))
	assert_true(_holds("full_throttle"))


func test_ghost_streak() -> void:
	_sim.state.flags[SecretBadges.FLAG_MISSED_STREAK] = 9
	assert_false(_holds("ghost_10"))
	_sim.state.flags[SecretBadges.FLAG_MISSED_STREAK] = 10
	assert_true(_holds("ghost_10"))


func test_real_secret_badges_all_have_predicates() -> void:
	var content: ContentDB = ContentDB.load_from_dir("res://data")
	var sim := Simulation.new(content, GameState.new())
	SecretBadges.register(sim)
	for badge: AchievementDef in content.achievements:
		if badge.condition.get("type") == "custom":
			var name: String = str(badge.condition.get("name"))
			assert_true(sim.custom_conditions.has(name), "predicate for " + name)
