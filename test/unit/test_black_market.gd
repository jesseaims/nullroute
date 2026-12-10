extends GutTest

var _sim: Simulation


func before_each() -> void:
	_sim = Simulation.new(TestContent.economy_db(), GameState.new())
	assert_true(_sim.content.is_valid(), str(_sim.content.errors))


func _status(item_id: String) -> BlackMarket.Status:
	return BlackMarket.status(_sim.state, _sim.content, item_id)


func test_status_reflects_credits_requirements_and_ownership() -> void:
	assert_eq(_status("theme_amber"), BlackMarket.Status.TOO_EXPENSIVE)
	_sim.state.credits = 100
	assert_eq(_status("theme_amber"), BlackMarket.Status.AFFORDABLE)
	assert_eq(_status("slot_2"), BlackMarket.Status.LOCKED, "needs slot_1 first")
	assert_eq(_status("unknown"), BlackMarket.Status.LOCKED)
	assert_true(BlackMarket.buy(_sim, "slot_1"))
	assert_eq(_status("slot_1"), BlackMarket.Status.OWNED)
	assert_eq(_status("slot_2"), BlackMarket.Status.AFFORDABLE)


func test_buy_theme_spends_credits_and_owns_it() -> void:
	_sim.state.credits = 15
	assert_true(BlackMarket.buy(_sim, "theme_amber"))
	assert_eq(_sim.state.credits, 5)
	assert_true(BlackMarket.owns_theme(_sim.state, "amber"))
	assert_false(BlackMarket.buy(_sim, "theme_amber"), "already owned")
	assert_false(BlackMarket.buy(_sim, "theme_ice"), "too expensive")
	assert_eq(_sim.state.credits, 5)


func test_upgrade_effects_reach_the_simulation() -> void:
	_sim.state.credits = 100
	assert_eq(_sim.totals().op_slots, 0)
	BlackMarket.buy(_sim, "slot_1")
	assert_eq(_sim.totals().op_slots, 1)
	BlackMarket.buy(_sim, "slot_2")
	assert_eq(_sim.totals().op_slots, 2)


func test_upgrades_and_themes_survive_prestige() -> void:
	_sim.state.credits = 100
	BlackMarket.buy(_sim, "slot_1")
	BlackMarket.buy(_sim, "theme_amber")
	_sim.state.run_hashes = BigNum.from_float(1e12)
	Prestige.perform(_sim, 0)
	assert_eq(_sim.totals().op_slots, 1)
	assert_true(BlackMarket.owns_theme(_sim.state, "amber"))
	assert_eq(_sim.state.credits, 60)


func test_time_capsule_grants_idle_production_and_can_be_bought_again() -> void:
	_sim.state.generators["beta"] = 1
	_sim.mark_dirty()
	_sim.state.credits = 10
	assert_true(BlackMarket.buy(_sim, "capsule"))
	assert_true(_sim.state.hashes.approx_eq(BigNum.from_float(1000)))
	assert_true(_sim.state.lifetime_hashes.approx_eq(BigNum.from_float(1000)))
	assert_true(BlackMarket.buy(_sim, "capsule"))
	assert_eq(_sim.state.market_items["capsule"], 2)
	assert_eq(_sim.state.credits, 0)


func test_default_theme_is_always_owned_and_active_falls_back() -> void:
	var state: GameState = _sim.state
	var content: ContentDB = _sim.content
	assert_true(BlackMarket.owns_theme(state, ContentDB.DEFAULT_THEME))
	assert_eq(BlackMarket.active_theme(state, content), ContentDB.DEFAULT_THEME)
	assert_false(BlackMarket.equip_theme(state, content, "amber"), "not owned")
	assert_false(BlackMarket.equip_theme(state, content, "nope"))
	state.themes_owned["amber"] = true
	assert_true(BlackMarket.equip_theme(state, content, "amber"))
	assert_eq(BlackMarket.active_theme(state, content), "amber")
	state.themes_owned.erase("amber")
	assert_eq(BlackMarket.active_theme(state, content), ContentDB.DEFAULT_THEME)
	assert_true(BlackMarket.equip_theme(state, content, ContentDB.DEFAULT_THEME))
	assert_eq(state.active_theme, "")


func test_fragments_unlock_the_next_locked_theme() -> void:
	var state: GameState = _sim.state
	var content: ContentDB = _sim.content
	state.themes_owned["amber"] = true
	assert_eq(BlackMarket.next_locked_theme(state, content).theme, "ice")
	assert_eq(BlackMarket.add_fragment(state, content), "")
	assert_eq(state.theme_fragments, 1)
	assert_eq(BlackMarket.add_fragment(state, content), "ice")
	assert_eq(state.theme_fragments, 0)
	assert_null(BlackMarket.next_locked_theme(state, content))
	assert_eq(BlackMarket.add_fragment(state, content), "")
	assert_eq(state.theme_fragments, 0)


func test_market_state_survives_a_save_round_trip() -> void:
	var state: GameState = _sim.state
	state.themes_owned["amber"] = true
	state.active_theme = "amber"
	state.market_items["slot_1"] = 1
	state.market_items["capsule"] = 3
	state.theme_fragments = 1
	var restored: GameState = SaveCodec.state_from_dict(SaveCodec.state_to_dict(state))
	assert_eq(restored.themes_owned, state.themes_owned)
	assert_eq(restored.active_theme, "amber")
	assert_eq(restored.market_items, state.market_items)
	assert_eq(restored.theme_fragments, 1)


func test_pre_phase_5_market_block_loads_with_defaults() -> void:
	var data: Dictionary = SaveCodec.state_to_dict(GameState.new())
	data["black_market"] = {"themes": ["default"], "items": []}
	data["operations"] = {"slots": []}
	var restored: GameState = SaveCodec.state_from_dict(data)
	assert_true(restored.themes_owned.is_empty())
	assert_eq(restored.active_theme, "")
	assert_true(restored.market_items.is_empty())
	assert_true(restored.operations.is_empty())
	data.erase("black_market")
	data.erase("operations")
	restored = SaveCodec.state_from_dict(data)
	assert_true(restored.themes_owned.is_empty())
	assert_true(restored.operations.is_empty())


func test_icon_items_are_owned_once_and_listed_in_shop_order() -> void:
	var state: GameState = _sim.state
	state.credits = 100
	assert_true(BlackMarket.owns_icon(state, _sim.content, ""), "the default icon is always owned")
	assert_false(BlackMarket.owns_icon(state, _sim.content, "neon"))
	assert_eq(_status("icon_halo"), BlackMarket.Status.LOCKED, "needs a prestige")
	assert_true(BlackMarket.buy(_sim, "icon_neon"))
	assert_eq(state.credits, 93)
	assert_eq(_status("icon_neon"), BlackMarket.Status.OWNED)
	assert_false(BlackMarket.buy(_sim, "icon_neon"), "already owned")
	assert_true(BlackMarket.owns_icon(state, _sim.content, "neon"))
	state.prestiges = 1
	assert_true(BlackMarket.buy(_sim, "icon_halo"))
	var owned: Array[String] = []
	for item: MarketItemDef in BlackMarket.owned_icons(state, _sim.content):
		owned.append(item.icon)
	assert_eq(owned, ["neon", "halo"] as Array[String])
	assert_false(BlackMarket.owns_icon(state, _sim.content, "unknown"))


func test_icon_items_have_no_effects_on_the_simulation() -> void:
	_sim.state.credits = 100
	var before: int = _sim.totals().op_slots
	BlackMarket.buy(_sim, "icon_neon")
	assert_eq(_sim.totals().op_slots, before)
