class_name TestContent
extends RefCounted
## Small hand-made content set for tests. Values chosen so results can be computed by hand.

const BALANCE: Dictionary = {
	"production": {"zd_unit_bonus": 0.01, "kf_unit_bonus": 0.1, "milestone_factor": 2},
	"tap": {"base_value": 1, "auto_tap_rate": 6},
	"overclock":
	{
		"meter_max": 100,
		"meter_per_tap": 2,
		"decay_delay_s": 2,
		"decay_per_s": 5,
		"power": 3,
		"duration_s": 20,
		"cooldown_s": 120,
	},
	"generators": {"reveal_ratio": 0.5},
	"upgrades": {"tease_ratio": 0.5},
	"offline":
	{
		"cap_hours": 4,
		"efficiency": 0.5,
		"max_elapsed_days": 7,
		"cron_step_s": 60,
		"cron_max_steps": 720,
	},
	"prestige": {"base": "1e12", "exponent": 0.5, "panic_window_s": 120},
	"singularity": {"base_zd": 100, "kf_scale": 2, "exponent": 0.5},
	"operations":
	{
		"unlock_lifetime_hashes": "1e6",
		"base_slots": 1,
		"max_slots": 4,
		"min_cost_rate": 1,
		"fragments_per_theme": 2,
	},
	"seasons": {"production_mult": 1.5},
	"auto_buy": {"interval_s": 1, "max_spend_fraction": 0.25},
	"notifications": {"comeback_h": 24, "min_delay_s": 60, "merge_window_s": 3600},
	"secrets": {"ghost_streak": 10, "hoarder_run_hashes": "1e9", "minimalist_run_hashes": "1e6"},
	"simulation": {"step_s": 0.1, "max_catch_up_s": 1.0},
	"save": {"autosave_interval_s": 10},
	"ui":
	{
		"unlock_rigs_lifetime_hashes": 15,
		"unlock_upgrades_rigs_owned": 1,
		"welcome_back_min_s": 60,
	},
	"features":
	{
		"backup_reminder": true,
		"backup_reminder_days": 5,
		"backup_reminder_snooze_hours": 24,
	},
}


static func generators() -> Array:
	return [
		{
			"id": "alpha",
			"tier": 1,
			"name_key": "GEN_ALPHA_NAME",
			"desc_key": "GEN_ALPHA_DESC",
			"base_cost": "10",
			"base_prod": "1",
			"growth": 1.5,
			"glyph": "a",
			"milestones": [2, 4],
		},
		{
			"id": "beta",
			"tier": 2,
			"name_key": "GEN_BETA_NAME",
			"desc_key": "GEN_BETA_DESC",
			"base_cost": "100",
			"base_prod": "10",
			"growth": 2.0,
			"glyph": "b",
			"milestones": [5],
		},
	]


static func upgrades() -> Array:
	return [
		_upgrade(
			"alpha_x2",
			"10",
			[_owned("alpha", 1)],
			[{"type": "gen_mult", "target": "alpha", "factor": 2}]
		),
		_upgrade("global_x15", "1000", [], [{"type": "global_mult", "factor": 1.5}]),
		_upgrade("pool_10", "1000", [], [{"type": "global_add", "amount": 0.1}]),
		_upgrade("tap_plus2", "5", [], [{"type": "tap_add", "amount": 2}]),
		_upgrade("tap_x3", "5", [], [{"type": "tap_mult", "factor": 3}]),
		_upgrade("tap_rate10", "5", [], [{"type": "tap_rate_pct", "pct": 10}]),
		_upgrade("cheap_beta", "5", [], [{"type": "cost_mult", "target": "beta", "factor": 0.5}]),
		_upgrade(
			"synergy_ab",
			"5",
			[],
			[{"type": "synergy", "target": "beta", "source": "alpha", "pct": 10}]
		),
		_upgrade("needs_beta_4", "5", [_owned("beta", 4)], [{"type": "global_mult", "factor": 2}]),
	]


## Valid content database built from the fixtures above.
static func db() -> ContentDB:
	return ContentDB.from_data(generators(), upgrades(), BALANCE.duplicate(true))


## Like db(), plus badges, Exploit Tree and events from the fixtures below.
static func meta_db() -> ContentDB:
	var content: ContentDB = db()
	content.add_meta(achievements(), exploits(), events())
	return content


## Like meta_db(), plus Operations, Black Market, story and two themes.
static func economy_db() -> ContentDB:
	var content: ContentDB = ContentDB.from_data(
		generators(), upgrades(), BALANCE.duplicate(true), themes()
	)
	content.add_meta(achievements(), exploits(), events())
	content.add_economy(operations(), market(), story())
	return content


static func themes() -> Array:
	var colors: Dictionary = {}
	for key: String in ContentDB.THEME_COLORS:
		colors[key] = "#808080"
	colors["background"] = "#000000"
	colors["text"] = "#FFFFFF"
	return [
		{"id": "phosphor", "name_key": "THEME_PHOSPHOR_NAME", "colors": colors},
		{"id": "amber", "name_key": "THEME_AMBER_NAME", "colors": colors},
		{"id": "ice", "name_key": "THEME_ICE_NAME", "colors": colors},
	]


## Target "alpha_corp" (open at 1e6 lifetime) and "beta_corp" (1e9). Tier i lasts 100 * (i + 1) s,
## costs 10 * (i + 1) seconds of production and pays 5 * (i + 1) Credits; loot chance 0.5.
static func operations() -> Array:
	return [_target("alpha_corp", "1e6"), _target("beta_corp", "1e9")]


static func market() -> Array:
	return [
		_item("theme_amber", "theme", 10, {"theme": "amber"}),
		_item("theme_ice", "theme", 20, {"theme": "ice"}),
		_item("slot_1", "upgrade", 30, {"effects": [{"type": "op_slots", "add": 1}]}),
		_item(
			"slot_2",
			"upgrade",
			40,
			{
				"effects": [{"type": "op_slots", "add": 1}],
				"requires": [{"type": "market_owned", "id": "slot_1"}],
			}
		),
		_item("capsule", "consumable", 5, {"grant_production_s": 100}),
		_item("icon_neon", "icon", 7, {"icon": icon("neon", "glyph")}),
		_item(
			"icon_halo",
			"icon",
			9,
			{"icon": icon("halo", "ring"), "requires": [{"type": "prestiges", "min": 1}]}
		),
	]


## Like economy_db(), plus two seasons ("spooky" Oct 30 - Nov 1, "frosty" Dec 30 - Jan 2, which
## wraps the year) and a seasonal theme and icon for "spooky".
static func seasonal_db() -> ContentDB:
	var content: ContentDB = ContentDB.from_data(
		generators(), upgrades(), BALANCE.duplicate(true), themes()
	)
	content.add_meta(achievements(), exploits(), events())
	var items: Array = market()
	(
		items
		. append(
			{
				"id": "theme_ice_spooky",
				"kind": "theme",
				"season": "spooky",
				"cost_tokens": 6,
				"theme": "ice",
				"name_key": "MKT_THEME_ICE_SPOOKY_NAME",
				"desc_key": "MKT_THEME_ICE_SPOOKY_DESC",
			}
		)
	)
	(
		items
		. append(
			{
				"id": "icon_spooky",
				"kind": "icon",
				"season": "spooky",
				"cost_tokens": 4,
				"icon": icon("spooky", "glyph"),
				"name_key": "MKT_ICON_SPOOKY_NAME",
				"desc_key": "MKT_ICON_SPOOKY_DESC",
			}
		)
	)
	content.add_economy(operations(), items, story(), seasons())
	return content


static func seasons() -> Array:
	return [season("spooky", [10, 30], [11, 1]), season("frosty", [12, 30], [1, 2])]


static func season(season_id: String, start: Array, end: Array) -> Dictionary:
	var upper: String = season_id.to_upper()
	return {
		"id": season_id,
		"name_key": "SEASON_%s_NAME" % upper,
		"desc_key": "SEASON_%s_DESC" % upper,
		"token_key": "SEASON_%s_TOKEN" % upper,
		"start": start,
		"end": end,
		"event_name_keys": ["EVENT_%s_1" % upper, "EVENT_%s_2" % upper],
		"tokens_min": 2,
		"tokens_max": 3,
	}


## The "icon" object of an icon item.
static func icon(icon_id: String, style: String) -> Dictionary:
	return {
		"id": icon_id,
		"style": style,
		"background": "#000000",
		"panel": "#111111",
		"accent": "#22FF44",
	}


static func story() -> Array:
	return [
		{"id": "tap_1", "key": "STORY_TAP_1", "condition": {"type": "taps_total", "min": 1}},
		{"id": "tap_10", "key": "STORY_TAP_10", "condition": {"type": "taps_total", "min": 10}},
		{"id": "alpha_1", "key": "STORY_ALPHA_1", "condition": _owned("alpha", 1)},
	]


static func _target(target_id: String, unlock: String) -> Dictionary:
	var tiers: Array = []
	for i: int in ContentDB.OPERATION_TIERS:
		(
			tiers
			. append(
				{
					"duration_s": 100 * (i + 1),
					"cost_rate_seconds": 10 * (i + 1),
					"reward_credits": 5 * (i + 1),
					"loot_chance": 0.5,
				}
			)
		)
	return {
		"id": target_id,
		"name_key": "OPS_%s_NAME" % target_id.to_upper(),
		"desc_key": "OPS_%s_DESC" % target_id.to_upper(),
		"unlock_lifetime_hashes": unlock,
		"tiers": tiers,
	}


static func _item(item_id: String, kind: String, cost: int, extra: Dictionary) -> Dictionary:
	var item: Dictionary = {
		"id": item_id,
		"kind": kind,
		"name_key": "MKT_%s_NAME" % item_id.to_upper(),
		"desc_key": "MKT_%s_DESC" % item_id.to_upper(),
		"cost_credits": cost,
	}
	item.merge(extra)
	return item


static func achievements() -> Array:
	return [
		_badge("alpha_1", _owned("alpha", 1), false),
		_badge("taps_10", {"type": "taps_total", "min": 10}, false),
		_badge("secret_jackpot", {"type": "custom", "name": "jackpot"}, true),
	]


static func exploits() -> Array:
	return [
		_exploit("x_root", 1, [], [{"type": "global_mult", "factor": 2}]),
		_exploit(
			"x_child",
			2,
			[{"type": "exploit_owned", "id": "x_root"}],
			[{"type": "offline_cap_hours", "hours": 4}]
		),
		_exploit("x_auto", 1, [], [{"type": "auto_buy", "target": "alpha"}]),
		_exploit("x_events", 1, [], [{"type": "event_interval_mult", "factor": 0.5}]),
		_kernel("k_root", 1, [], [{"type": "global_mult", "factor": 2}]),
		_kernel(
			"k_zd",
			2,
			[{"type": "exploit_owned", "id": "k_root"}],
			[{"type": "zd_gain_mult", "factor": 2}]
		),
	]


static func events() -> Dictionary:
	return {
		"first_delay_s": 90,
		"interval_min_s": 180,
		"interval_max_s": 420,
		"lifetime_s": 12,
		"kinds": [{"id": "trace", "name_key": "EVENT_TRACE_NAME"}],
		"rewards":
		[
			{"id": "lump_sum", "weight": 45, "min_s": 60, "max_s": 300, "min_taps": 20},
			{"id": "production_frenzy", "weight": 30, "factor": 7, "duration_s": 30},
			{"id": "tap_frenzy", "weight": 15, "factor": 20, "duration_s": 15},
			{"id": "free_rig", "weight": 5, "min_tier": 2},
			{"id": "data_cache", "weight": 5, "min_credits": 1, "max_credits": 3},
		],
	}


static func _badge(badge_id: String, condition: Dictionary, secret: bool) -> Dictionary:
	return {
		"id": badge_id,
		"name_key": "ACH_%s_NAME" % badge_id.to_upper(),
		"desc_key": "ACH_%s_DESC" % badge_id.to_upper(),
		"condition": condition,
		"secret": secret,
		"bonus_pct": 1,
	}


static func _exploit(exploit_id: String, cost: int, requires: Array, effects: Array) -> Dictionary:
	return {
		"id": exploit_id,
		"branch": "brute_force",
		"pos": [0, 0],
		"cost": cost,
		"requires": requires,
		"name_key": "EXP_%s_NAME" % exploit_id.to_upper(),
		"desc_key": "EXP_%s_DESC" % exploit_id.to_upper(),
		"effects": effects,
	}


static func _kernel(module_id: String, cost: int, requires: Array, effects: Array) -> Dictionary:
	var node: Dictionary = _exploit(module_id, cost, requires, effects)
	node["layer"] = "kernel"
	node["branch"] = "kernel"
	return node


static func _owned(rig_id: String, count: int) -> Dictionary:
	return {"type": "gen_owned", "id": rig_id, "min": count}


static func _upgrade(
	upgrade_id: String, cost: String, requires: Array, effects: Array
) -> Dictionary:
	return {
		"id": upgrade_id,
		"category": "global",
		"name_key": "UPG_%s_NAME" % upgrade_id.to_upper(),
		"desc_key": "UPG_%s_DESC" % upgrade_id.to_upper(),
		"cost": {"currency": "hashes", "amount": cost},
		"requires": requires,
		"effects": effects,
	}
