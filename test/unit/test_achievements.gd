extends GutTest

var _sim: Simulation


func before_each() -> void:
	_sim = Simulation.new(TestContent.meta_db(), GameState.new())
	SecretBadges.register(_sim)


func test_unlocks_once_when_condition_holds() -> void:
	assert_true(Achievements.check(_sim).is_empty())
	_sim.state.generators["alpha"] = 1
	var newly: Array[AchievementDef] = Achievements.check(_sim)
	assert_eq(newly.size(), 1)
	assert_eq(newly[0].id, "alpha_1")
	assert_true(Achievements.check(_sim).is_empty(), "never twice")
	assert_eq(Achievements.unlocked_count(_sim.state, _sim.content), 1)


func test_each_badge_adds_one_percent_to_the_additive_pool() -> void:
	_sim.state.generators["alpha"] = 1
	_sim.mark_dirty()
	var before: float = _sim.rate().to_float()
	Achievements.check(_sim)
	assert_almost_eq(_sim.rate().to_float(), before * 1.01, 1e-9)
	assert_almost_eq(_sim.totals().global_add, 0.01, 1e-12)


func test_progress() -> void:
	var taps: AchievementDef = _sim.content.achievement("taps_10")
	_sim.state.taps_total = 4
	assert_almost_eq(Achievements.progress(_sim, taps), 0.4, 1e-9)
	_sim.state.taps_total = 10
	Achievements.check(_sim)
	_sim.state.taps_total = 0
	assert_eq(Achievements.progress(_sim, taps), 1.0, "unlocked stays full")


func test_secret_badge_uses_custom_predicate() -> void:
	_sim.state.flags[SecretBadges.FLAG_JACKPOT] = true
	var ids: Array[String] = []
	for badge: AchievementDef in Achievements.check(_sim):
		ids.append(badge.id)
	assert_true("secret_jackpot" in ids)


func test_unknown_ids_in_state_are_ignored() -> void:
	_sim.state.achievements["removed_badge"] = true
	_sim.mark_dirty()
	assert_eq(_sim.totals().global_add, 0.0)
