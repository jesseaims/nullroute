extends GutTest

var _sim: Simulation


func before_each() -> void:
	_sim = Simulation.new(TestContent.seasonal_db(), GameState.new())
	assert_true(_sim.content.is_valid(), str(_sim.content.errors))


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	return rng


func _season_id(month: int, day: int) -> String:
	var season: SeasonDef = Seasons.active(_sim.content, month, day)
	return season.id if season != null else ""


func test_active_season_includes_both_ends() -> void:
	assert_eq(_season_id(10, 29), "")
	assert_eq(_season_id(10, 30), "spooky")
	assert_eq(_season_id(10, 31), "spooky")
	assert_eq(_season_id(11, 1), "spooky")
	assert_eq(_season_id(11, 2), "")


func test_active_season_wraps_the_new_year() -> void:
	assert_eq(_season_id(12, 29), "")
	assert_eq(_season_id(12, 30), "frosty")
	assert_eq(_season_id(12, 31), "frosty")
	assert_eq(_season_id(1, 1), "frosty")
	assert_eq(_season_id(1, 2), "frosty")
	assert_eq(_season_id(1, 3), "")
	assert_eq(_season_id(6, 15), "")


func test_next_season() -> void:
	assert_eq(Seasons.next(_sim.content, 6, 1).id, "spooky")
	assert_eq(Seasons.next(_sim.content, 10, 30).id, "frosty", "a running one does not count")
	assert_eq(Seasons.next(_sim.content, 12, 31).id, "spooky", "wraps to next year")
	assert_null(Seasons.next(TestContent.economy_db(), 6, 1))


func test_real_data_seasons_match_the_brief() -> void:
	var content: ContentDB = ContentDB.load_from_dir("res://data")
	assert_true(content.is_valid(), str(content.errors))
	assert_eq(content.seasons.size(), 4)
	var expected: Dictionary = {
		"halloween": [Vector2i(10, 24), Vector2i(11, 2)],
		"year_end": [Vector2i(12, 15), Vector2i(1, 6)],
		"glitch_day": [Vector2i(4, 1), Vector2i(4, 3)],
		"heatwave": [Vector2i(7, 15), Vector2i(8, 15)],
	}
	for entry: SeasonDef in content.seasons:
		assert_eq([entry.start, entry.end], expected[entry.id], entry.id)
		var shop: Array[MarketItemDef] = Seasons.shop(content, entry.id)
		assert_eq(shop.size(), 2, "%s sells a theme and an icon" % entry.id)
	assert_null(Seasons.active(content, 12, 10))
	assert_eq(Seasons.active(content, 1, 6).id, "year_end")


func test_production_mult() -> void:
	assert_almost_eq(Seasons.production_mult(_sim.content, null), 1.0, 1e-9)
	var spooky: SeasonDef = _sim.content.season("spooky")
	assert_almost_eq(Seasons.production_mult(_sim.content, spooky), 1.5, 1e-9)


func test_simulation_applies_the_season_mult() -> void:
	_sim.state.generators = {"alpha": 10}
	_sim.mark_dirty()
	var before: BigNum = _sim.rate()
	_sim.set_season("spooky", 1.5)
	var during: BigNum = _sim.rate()
	assert_almost_eq(during.to_float() / before.to_float(), 1.5, 1e-9)
	_sim.set_season("", 1.0)
	assert_almost_eq(_sim.rate().to_float(), before.to_float(), 1e-9)


func test_award_adds_tokens_in_range() -> void:
	var spooky: SeasonDef = _sim.content.season("spooky")
	var rng: RandomNumberGenerator = _rng()
	var total: int = 0
	for i: int in 20:
		var amount: int = Seasons.award(_sim.state, spooky, rng)
		assert_between(amount, 2, 3)
		total += amount
	assert_eq(Seasons.tokens(_sim.state, "spooky"), total)
	assert_eq(Seasons.tokens(_sim.state, "frosty"), 0)


func test_seasonal_items_sell_only_in_their_season_for_tokens() -> void:
	var state: GameState = _sim.state
	var content: ContentDB = _sim.content
	state.credits = 1000
	assert_eq(BlackMarket.status(state, content, "icon_spooky"), BlackMarket.Status.LOCKED)
	assert_false(BlackMarket.buy(_sim, "icon_spooky"), "not in season")
	_sim.set_season("frosty", 1.5)
	assert_false(BlackMarket.buy(_sim, "icon_spooky"), "another season")
	_sim.set_season("spooky", 1.5)
	assert_eq(
		BlackMarket.status(state, content, "icon_spooky", "spooky"),
		BlackMarket.Status.TOO_EXPENSIVE,
		"Credits do not count"
	)
	state.season_tokens["spooky"] = 5
	assert_true(BlackMarket.buy(_sim, "icon_spooky"))
	assert_eq(Seasons.tokens(state, "spooky"), 1)
	assert_eq(state.credits, 1000)
	assert_true(BlackMarket.owns_icon(state, content, "spooky"))
	_sim.set_season("", 1.0)
	assert_eq(BlackMarket.status(state, content, "icon_spooky"), BlackMarket.Status.OWNED)
	assert_true(BlackMarket.owns_icon(state, content, "spooky"), "kept after the season")


func test_seasonal_theme_is_owned_and_never_looted() -> void:
	var state: GameState = _sim.state
	state.theme_fragments = 0
	BlackMarket.buy(_sim, "theme_amber")
	state.credits = 100
	BlackMarket.buy(_sim, "theme_amber")
	BlackMarket.buy(_sim, "theme_ice")
	assert_null(
		BlackMarket.next_locked_theme(state, _sim.content), "seasonal items are not loot targets"
	)
	_sim.set_season("spooky", 1.5)
	state.season_tokens["spooky"] = 6
	assert_eq(
		BlackMarket.status(state, _sim.content, "theme_ice_spooky", "spooky"),
		BlackMarket.Status.OWNED,
		"its theme is already owned"
	)


func test_seasonal_items_survive_prestige() -> void:
	_sim.set_season("spooky", 1.5)
	_sim.state.season_tokens["spooky"] = 10
	BlackMarket.buy(_sim, "icon_spooky")
	Prestige.reset_run(_sim, 0)
	assert_true(BlackMarket.owns_icon(_sim.state, _sim.content, "spooky"))
	assert_eq(Seasons.tokens(_sim.state, "spooky"), 6)


func test_director_uses_seasonal_names_and_grants_tokens() -> void:
	var director := EventDirector.new(_sim.content, _rng())
	_sim.set_season("spooky", 1.5)
	_sim.state.events_next_in_s = 0.001
	assert_eq(director.tick(_sim, 0.5, true), EventDirector.SPAWNED)
	assert_has(["EVENT_SPOOKY_1", "EVENT_SPOOKY_2"], str(director.active["name_key"]))
	var report: Dictionary = director.catch_event(_sim)
	assert_between(int(report["tokens"]), 2, 3)
	assert_eq(Seasons.tokens(_sim.state, "spooky"), int(report["tokens"]))


func test_director_without_season_gives_no_tokens() -> void:
	var director := EventDirector.new(_sim.content, _rng())
	_sim.state.events_next_in_s = 0.001
	director.tick(_sim, 0.5, true)
	assert_false(str(director.active["name_key"]).begins_with("EVENT_SPOOKY"))
	var report: Dictionary = director.catch_event(_sim)
	assert_false(report.has("tokens"))
	assert_true(_sim.state.season_tokens.is_empty())


func test_tokens_round_trip_through_the_save() -> void:
	_sim.state.season_tokens = {"spooky": 12, "frosty": 3}
	var text: String = SaveCodec.to_text(SaveCodec.encode(_sim.state, "0.1.0", 1))
	var loaded: GameState = SaveCodec.decode_text(text)["state"]
	assert_eq(loaded.season_tokens, _sim.state.season_tokens)


func test_season_validation() -> void:
	var cases: Dictionary = {
		"overlap":
		[TestContent.season("a", [1, 1], [1, 10]), TestContent.season("b", [1, 5], [2, 1])],
		"bad date": [TestContent.season("a", [2, 30], [3, 1])],
		"bad month": [TestContent.season("a", [13, 1], [3, 1])],
		"duplicate":
		[TestContent.season("a", [1, 1], [1, 2]), TestContent.season("a", [3, 1], [3, 2])],
	}
	var no_names: Dictionary = TestContent.season("a", [1, 1], [1, 2])
	no_names["event_name_keys"] = []
	cases["no names"] = [no_names]
	var bad_tokens: Dictionary = TestContent.season("a", [1, 1], [1, 2])
	bad_tokens["tokens_max"] = 1
	cases["tokens"] = [bad_tokens]
	for label: String in cases:
		var content: ContentDB = TestContent.db()
		content.add_economy(TestContent.operations(), [], [], cases[label])
		assert_false(content.is_valid(), label)


func test_seasonal_item_validation() -> void:
	var unknown: Dictionary = {
		"id": "icon_x",
		"kind": "icon",
		"season": "nope",
		"cost_tokens": 1,
		"icon": TestContent.icon("x", "glyph"),
		"name_key": "A",
		"desc_key": "B",
	}
	var upgrade: Dictionary = {
		"id": "up_x",
		"kind": "upgrade",
		"season": "spooky",
		"cost_tokens": 1,
		"effects": [],
		"name_key": "A",
		"desc_key": "B",
	}
	var no_cost: Dictionary = unknown.duplicate(true)
	no_cost["season"] = "spooky"
	no_cost.erase("cost_tokens")
	for item: Dictionary in [unknown, upgrade, no_cost]:
		var content: ContentDB = TestContent.db()
		content.add_economy(TestContent.operations(), [item], [], TestContent.seasons())
		assert_false(content.is_valid(), str(item["id"]))
