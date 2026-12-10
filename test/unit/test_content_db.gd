extends GutTest


func _db_with(gens: Array, upgs: Array, balance: Dictionary = TestContent.BALANCE) -> ContentDB:
	return ContentDB.from_data(gens, upgs, balance.duplicate(true))


func _has_error(db: ContentDB, fragment: String) -> bool:
	for message: String in db.errors:
		if message.contains(fragment):
			return true
	return false


func test_fixture_is_valid() -> void:
	var db: ContentDB = TestContent.db()
	assert_true(db.is_valid(), "\n".join(db.errors))
	assert_eq(db.generators.size(), 2)
	assert_eq(db.generators[0].id, "alpha")
	assert_not_null(db.upgrade("alpha_x2"))
	assert_null(db.upgrade("missing"))


func test_real_data_is_valid() -> void:
	var db: ContentDB = ContentDB.load_from_dir("res://data")
	assert_true(db.is_valid(), "\n".join(db.errors))
	assert_eq(db.generators.size(), 10)
	assert_eq(db.upgrades.size(), 78)
	assert_almost_eq(db.balance.get_float("overclock.power"), 3.0, 1e-12)
	assert_almost_eq(db.balance.get_big("prestige.base").to_float(), 1e12, 1.0)


func test_real_data_has_50_generator_upgrades() -> void:
	var db: ContentDB = ContentDB.load_from_dir("res://data")
	var count: int = 0
	for upg: UpgradeDef in db.upgrades:
		if upg.category == "generator":
			count += 1
	assert_eq(count, 50)


func test_duplicate_generator_id() -> void:
	var gens: Array = TestContent.generators()
	var dup: Dictionary = (gens[1] as Dictionary).duplicate(true)
	dup["id"] = "alpha"
	gens.append(dup)
	assert_true(_has_error(_db_with(gens, []), "duplicate id"))


func test_generators_must_increase() -> void:
	var gens: Array = TestContent.generators()
	(gens[1] as Dictionary)["base_cost"] = "5"
	(gens[1] as Dictionary)["base_prod"] = "0.5"
	var db: ContentDB = _db_with(gens, [])
	assert_true(_has_error(db, "must cost more"))
	assert_true(_has_error(db, "must produce more"))


func test_generator_numeric_sanity() -> void:
	var gens: Array = TestContent.generators()
	(gens[0] as Dictionary)["growth"] = 1.0
	(gens[0] as Dictionary)["base_cost"] = "-3"
	(gens[0] as Dictionary)["milestones"] = [10, 5]
	var db: ContentDB = _db_with(gens, [])
	assert_true(_has_error(db, "'growth' must be > 1"))
	assert_true(_has_error(db, "'base_cost' must be a numeric string"))
	assert_true(_has_error(db, "milestones must be increasing"))


func test_upgrade_references_must_resolve() -> void:
	var upgs: Array = TestContent.upgrades()
	(upgs[0] as Dictionary)["requires"] = [{"type": "gen_owned", "id": "ghost", "min": 1}]
	(upgs[1] as Dictionary)["effects"] = [{"type": "gen_mult", "target": "ghost", "factor": 2}]
	(upgs[2] as Dictionary)["requires"] = [{"type": "upgrade_owned", "id": "nope"}]
	var db: ContentDB = _db_with(TestContent.generators(), upgs)
	assert_true(_has_error(db, "unknown rig 'ghost'"))
	assert_true(_has_error(db, "unknown upgrade 'nope'"))


func test_upgrade_schema_errors() -> void:
	var upgs: Array = TestContent.upgrades()
	(upgs[0] as Dictionary)["effects"] = []
	(upgs[1] as Dictionary)["cost"] = {"currency": "gold", "amount": "5"}
	(upgs[2] as Dictionary)["category"] = "misc"
	(upgs[3] as Dictionary).erase("name_key")
	upgs.append((upgs[4] as Dictionary).duplicate(true))
	var db: ContentDB = _db_with(TestContent.generators(), upgs)
	assert_true(_has_error(db, "'effects' must not be empty"))
	assert_true(_has_error(db, "unknown currency 'gold'"))
	assert_true(_has_error(db, "unknown category 'misc'"))
	assert_true(_has_error(db, "'name_key' must be a non-empty string"))
	assert_true(_has_error(db, "duplicate id 'tap_x3'"))


func test_self_requirement() -> void:
	var upgs: Array = TestContent.upgrades()
	(upgs[0] as Dictionary)["requires"] = [{"type": "upgrade_owned", "id": "alpha_x2"}]
	assert_true(_has_error(_db_with(TestContent.generators(), upgs), "requires itself"))


func test_balance_missing_values() -> void:
	var balance: Dictionary = TestContent.BALANCE.duplicate(true)
	(balance["overclock"] as Dictionary).erase("power")
	(balance["prestige"] as Dictionary)["base"] = 12
	var db: ContentDB = _db_with(TestContent.generators(), [], balance)
	assert_true(_has_error(db, "'overclock.power' must be a number"))
	assert_true(_has_error(db, "'prestige.base' must be a numeric string"))


func test_wrong_top_level_types() -> void:
	var db: ContentDB = ContentDB.from_data({}, "x", [])
	assert_true(_has_error(db, "generators.json: must be an array"))
	assert_true(_has_error(db, "upgrades.json: must be an array"))
	assert_true(_has_error(db, "balance.json: must be an object"))


func test_missing_directory_reports_files() -> void:
	var db: ContentDB = ContentDB.load_from_dir("res://does_not_exist")
	assert_true(_has_error(db, "file not found"))


func test_string_keys() -> void:
	var keys: PackedStringArray = TestContent.db().string_keys()
	assert_has(keys, "GEN_ALPHA_NAME")
	assert_has(keys, "UPG_TAP_X3_DESC")


func _themes(colors: Dictionary) -> Array:
	return [{"id": "phosphor", "name_key": "THEME_PHOSPHOR_NAME", "colors": colors}]


func test_themes_parse_and_validate() -> void:
	var colors: Dictionary = {}
	for color_name: String in ContentDB.THEME_COLORS:
		colors[color_name] = "#102030"
	var db: ContentDB = ContentDB.from_data(
		TestContent.generators(), TestContent.upgrades(), TestContent.BALANCE, _themes(colors)
	)
	assert_true(db.is_valid(), "\n".join(db.errors))
	var parsed: Dictionary = db.themes["phosphor"]["colors"]
	assert_true((parsed["text"] as Color).is_equal_approx(Color.html("#102030")))
	assert_true(db.string_keys().has("THEME_PHOSPHOR_NAME"))
	colors.erase("accent")
	colors["text"] = "green-ish"
	var bad: ContentDB = ContentDB.from_data(
		TestContent.generators(), TestContent.upgrades(), TestContent.BALANCE, _themes(colors)
	)
	assert_eq(bad.errors.size(), 2)
	var missing: ContentDB = ContentDB.from_data(
		TestContent.generators(), TestContent.upgrades(), TestContent.BALANCE, []
	)
	assert_false(missing.is_valid())


func test_meta_fixture_is_valid() -> void:
	var db: ContentDB = TestContent.meta_db()
	assert_true(db.is_valid(), "\n".join(db.errors))
	assert_eq(db.achievements.size(), 3)
	assert_eq(db.exploit("x_child").cost, 2)
	assert_eq(db.events.reward("free_rig")["min_tier"], 2)
	assert_true(db.string_keys().has("EXP_X_ROOT_NAME"))
	assert_true(db.string_keys().has("EVENT_TRACE_NAME"))


func test_real_meta_data() -> void:
	var db: ContentDB = ContentDB.load_from_dir("res://data")
	assert_true(db.is_valid(), "\n".join(db.errors))
	assert_true(db.achievements.size() >= 60)
	assert_eq(db.exploits_in(ContentDB.LAYER_ZERO_DAY).size(), 30)
	assert_eq(db.exploits_in(ContentDB.LAYER_KERNEL).size(), 13)
	for node: ExploitDef in db.exploits:
		assert_true(node.branch in ContentDB.branches_for(node.layer))


func test_meta_errors() -> void:
	var db: ContentDB = TestContent.db()
	var badges: Array = TestContent.achievements()
	badges.append(badges[0].duplicate(true))
	badges.append({"id": "bad", "name_key": "A", "desc_key": "B", "condition": {"type": "nope"}})
	var nodes: Array = TestContent.exploits()
	(nodes[1] as Dictionary)["requires"] = [{"type": "exploit_owned", "id": "ghost"}]
	(nodes[0] as Dictionary)["cost"] = 0
	(nodes[2] as Dictionary)["branch"] = "magic"
	var events: Dictionary = TestContent.events()
	events["interval_max_s"] = 10
	(events["rewards"] as Array).append({"id": "pony", "weight": 1})
	db.add_meta(badges, nodes, events)
	var text: String = "\n".join(db.errors)
	assert_string_contains(text, "duplicate id")
	assert_string_contains(text, "unknown condition type 'nope'")
	assert_string_contains(text, "bonus_pct")
	assert_string_contains(text, "unknown exploit 'ghost'")
	assert_string_contains(text, "'cost' must be >= 1")
	assert_string_contains(text, "unknown branch 'magic'")
	assert_string_contains(text, "interval_min_s <= interval_max_s")
	assert_string_contains(text, "unknown reward 'pony'")


func test_meta_wrong_types() -> void:
	var db: ContentDB = TestContent.db()
	db.add_meta({}, {}, [])
	var text: String = "\n".join(db.errors)
	assert_string_contains(text, "achievements.json: must be an array")
	assert_string_contains(text, "exploits.json: must be an array")
	assert_string_contains(text, "events.json: must be an object")


func test_exploit_layers_are_validated() -> void:
	var nodes: Array = TestContent.exploits()
	(
		nodes
		. append(
			{
				"id": "bad_layer",
				"layer": "kernel",
				"branch": "brute_force",
				"pos": [0, 0],
				"cost": 1,
				"requires": [{"type": "exploit_owned", "id": "x_root"}],
				"name_key": "EXP_X_ROOT_NAME",
				"desc_key": "EXP_X_ROOT_DESC",
				"effects": [],
			}
		)
	)
	var db: ContentDB = TestContent.db()
	db.add_meta(TestContent.achievements(), nodes, TestContent.events())
	var text: String = "\n".join(db.errors)
	assert_string_contains(text, "unknown branch 'brute_force'")
	assert_string_contains(text, "requires 'x_root' from another layer")


func _db_with_market(market: Array) -> ContentDB:
	var db: ContentDB = ContentDB.from_data(
		TestContent.generators(), TestContent.upgrades(), TestContent.BALANCE, TestContent.themes()
	)
	db.add_meta(TestContent.achievements(), TestContent.exploits(), TestContent.events())
	db.add_economy(TestContent.operations(), market, TestContent.story())
	return db


func test_icon_items_parse_their_icon() -> void:
	var db: ContentDB = TestContent.economy_db()
	assert_true(db.is_valid(), str(db.errors))
	var halo: MarketItemDef = db.market_item("icon_halo")
	assert_eq(halo.kind, MarketItemDef.KIND_ICON)
	assert_eq(halo.icon, "halo")
	assert_eq(halo.icon_style, MarketItemDef.ICON_STYLE_RING)
	assert_true(halo.icon_colors["accent"].is_equal_approx(Color("#22FF44")))


func test_invalid_icon_items_are_reported() -> void:
	var market: Array = TestContent.market()
	var bad_id: Dictionary = (market[5] as Dictionary).duplicate(true)
	bad_id["id"] = "icon_bad_id"
	bad_id["icon"]["id"] = "Bad Id"
	var duplicate: Dictionary = (market[5] as Dictionary).duplicate(true)
	duplicate["id"] = "icon_neon_again"
	var bad_look: Dictionary = (market[5] as Dictionary).duplicate(true)
	bad_look["id"] = "icon_bad_look"
	bad_look["icon"] = {"id": "bad_look", "style": "spiral", "background": "nope"}
	var missing: Dictionary = (market[5] as Dictionary).duplicate(true)
	missing["id"] = "icon_missing"
	missing.erase("icon")
	var db: ContentDB = _db_with_market(market + [bad_id, duplicate, bad_look, missing])
	assert_true(_has_error(db, "icon id 'Bad Id'"), str(db.errors))
	assert_true(_has_error(db, "duplicate icon id 'neon'"), str(db.errors))
	assert_true(_has_error(db, "unknown icon style 'spiral'"), str(db.errors))
	assert_true(_has_error(db, "icon color 'background'"), str(db.errors))
	assert_true(_has_error(db, "icon color 'panel'"), str(db.errors))
	assert_true(_has_error(db, "needs an 'icon' object"), str(db.errors))
	assert_true(ContentDB.is_icon_id("zero_day2"))
	assert_false(ContentDB.is_icon_id(""))
