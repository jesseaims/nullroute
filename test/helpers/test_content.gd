class_name TestContent
extends RefCounted
## Small hand-made content set for tests. Values chosen so results can be computed by hand.

const BALANCE: Dictionary = {
	"production": {"zd_unit_bonus": 0.01, "milestone_factor": 2},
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
	"offline": {"cap_hours": 4, "efficiency": 0.5, "max_elapsed_days": 7},
	"prestige": {"base": "1e12", "exponent": 0.5, "panic_window_s": 120},
	"operations": {"unlock_lifetime_hashes": "1e6"},
	"auto_buy": {"interval_s": 1, "max_spend_fraction": 0.25},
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
