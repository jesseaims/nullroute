class_name BalanceSim
extends SceneTree
## Balance simulator: plays the game on the pure core with a virtual clock and reports pacing.
##
## Usage:
##   godot --headless -s tools/balance_sim.gd -- [--strategy=active|greedy_payback|idle_checker]
##       [--hours=N] [--tap-rate=N] [--check-every-h=N] [--prestige] [--campaign] [--out=path.md]
##       [--assert]
## Strategies:
##   greedy_payback  never taps; buys the candidate with the best payback as soon as possible.
##   active          greedy_payback plus tapping at --tap-rate taps/s and using overclock.
##   idle_checker    opens the app every --check-every-h hours, buys greedily, closes it again;
##                   time away earns the offline formula (rate * min(away, cap) * efficiency).
## --prestige (active only) keeps playing the first run until a reset would grant
## pacing.prestige_at_zd Zero-Days, resets, spends them in the Exploit Tree (best production gain
## per Zero-Day first) and times the second run to the first-prestige threshold.
## --campaign (active only) plays run after run for --hours, like a steady player: a run resets
## once it grants max(pacing.prestige_at_zd, half the Zero-Days earned in the cycle) or after
## CAMPAIGN_MAX_RUN_S, then spends every Zero-Day (production nodes first, then the cheapest).
## A Singularity happens as soon as one is available; Kernel modules are bought cheapest first.
## The report lists every run and checks the pacing targets marked "mode": "campaign".
## Badges are unlocked as in the game (each +1%); intrusion events are not simulated.
## --assert exits with code 1 when a pacing target in data/balance.json ("pacing") for the
## chosen strategy is missed by more than the tolerance.

const DATA_DIR: String = "res://data"
const STEP_S: float = 1.0
const REEVALUATE_EVERY_S: float = 5.0
const MAX_BUYS_PER_STEP: int = 50
const CHECKPOINT_EVERY_S: float = 600.0
const IDLE_SESSION_S: float = 60.0
const TRACKED_TIERS: Array[int] = [2, 3, 4, 5, 6, 7, 8, 9, 10]
## Campaign: a run that lasts this long resets with whatever it grants.
const CAMPAIGN_MAX_RUN_S: float = 7200.0
const CAMPAIGN_MODE: String = "campaign"

var strategy: String = "active"
var hours: float = 1.0
var tap_rate: float = 5.0
var check_every_h: float = 6.0
var prestige_cycle: bool = false
var campaign: bool = false

var _sim: Simulation
var _state: GameState
var _content: ContentDB
var _time_s: float = 0.0
## Milestone id -> first time reached (seconds).
var _reached: Dictionary[String, float] = {}
var _purchase_log: PackedStringArray = []
var _checkpoints: PackedStringArray = []
var _target: Dictionary = {}
var _next_evaluation_s: float = 0.0
## Time of the reset when --prestige is used (-1 before it).
var _prestige_at_s: float = -1.0
var _exploit_log: PackedStringArray = []
## Campaign: start of the current run and of the current Singularity cycle, run rows.
var _run_start_s: float = 0.0
var _cycle_start_s: float = 0.0
var _runs: PackedStringArray = []


func _init() -> void:
	var options: Dictionary = parse_args(OS.get_cmdline_user_args())
	strategy = str(options.get("strategy", strategy))
	hours = float(options.get("hours", hours))
	tap_rate = float(options.get("tap-rate", tap_rate))
	check_every_h = float(options.get("check-every-h", check_every_h))
	prestige_cycle = options.has("prestige")
	campaign = options.has("campaign")
	_content = ContentDB.load_from_dir(DATA_DIR)
	if not _content.is_valid():
		printerr("balance_sim: invalid content:\n%s" % "\n".join(_content.errors))
		quit(1)
		return
	if not strategy in ["active", "greedy_payback", "idle_checker"]:
		printerr("balance_sim: unknown strategy '%s'" % strategy)
		quit(2)
		return
	run()
	var report: String = build_report()
	print(report)
	if options.has("out"):
		var file: FileAccess = FileAccess.open(str(options["out"]), FileAccess.WRITE)
		if file != null:
			file.store_string(report)
			file.close()
	var failures: PackedStringArray = check_targets()
	if options.has("assert") and not failures.is_empty():
		for failure: String in failures:
			printerr("balance_sim: %s" % failure)
		quit(1)
		return
	quit(0)


## Parses "--key=value" and "--flag" arguments.
static func parse_args(args: PackedStringArray) -> Dictionary:
	var options: Dictionary = {}
	for arg: String in args:
		if not arg.begins_with("--"):
			continue
		var parts: PackedStringArray = arg.substr(2).split("=", true, 1)
		options[parts[0]] = parts[1] if parts.size() == 2 else true
	return options


## Runs the whole simulation for the configured strategy and horizon.
func run() -> void:
	_state = GameState.new()
	_sim = Simulation.new(_content, _state)
	SecretBadges.register(_sim)
	var horizon_s: float = hours * 3600.0
	if strategy == "idle_checker":
		_run_idle(horizon_s)
	else:
		_run_active(horizon_s, strategy == "active")


func _run_active(horizon_s: float, tapping: bool) -> void:
	var tap_budget: float = 0.0
	var next_checkpoint: float = CHECKPOINT_EVERY_S
	while _time_s < horizon_s:
		if tapping:
			tap_budget += tap_rate * STEP_S
			while tap_budget >= 1.0:
				_sim.tap()
				tap_budget -= 1.0
			if Overclock.can_activate(_state, _content.balance):
				_sim.activate_overclock()
		_sim.tick(STEP_S)
		_time_s += STEP_S
		_buy_greedy(tapping)
		_track_milestones()
		if _time_s >= next_checkpoint:
			_checkpoint()
			next_checkpoint += CHECKPOINT_EVERY_S
		if campaign:
			_campaign_step()
			continue
		if prestige_cycle and _prestige_at_s < 0.0 and _ready_for_reset():
			_reset()
		if _reached.has("second_run"):
			break
		if not prestige_cycle and _reached.has("first_prestige"):
			break


func _ready_for_reset() -> bool:
	var wanted: int = int(_content.balance.get_float("pacing.prestige_at_zd", 1.0))
	return Prestige.gain(_sim) >= wanted


## Campaign: Singularity when available, otherwise Wipe & Reinstall once the run is worth it.
func _campaign_step() -> void:
	if Singularity.can_perform(_sim):
		var kf: int = Singularity.perform(_sim, 0)
		var cycle: float = _time_s - _cycle_start_s
		if _state.singularities == 1:
			_reached["first_singularity"] = _time_s
		if _state.singularities == 2:
			_reached["second_singularity"] = cycle
		_buy_cheapest(ContentDB.LAYER_KERNEL)
		_runs.append(
			(
				"| S%d | %s | cycle %s | +%d KF | %d modules |"
				% [_state.singularities, _clock(_time_s), _clock(cycle), kf, _owned_kernel()]
			)
		)
		_run_start_s = _time_s
		_cycle_start_s = _time_s
		_target = {}
		return
	var gain: int = Prestige.gain(_sim)
	var wanted: int = maxi(
		int(_content.balance.get_float("pacing.prestige_at_zd", 1.0)), _state.zd_earned_cycle / 2
	)
	var long_run: bool = _time_s - _run_start_s >= CAMPAIGN_MAX_RUN_S
	if gain < 1 or (gain < wanted and not long_run):
		return
	var duration: float = _time_s - _run_start_s
	_reset()
	_buy_cheapest(ContentDB.LAYER_ZERO_DAY)
	(
		_runs
		. append(
			(
				"| %d | %s | %s | +%d ZD | %d earned, %d nodes |"
				% [
					_runs.size() + 1,
					_clock(_time_s),
					_clock(duration),
					gain,
					_state.zd_earned_cycle,
					_state.exploits.size(),
				]
			)
		)
	)
	_run_start_s = _time_s


## Campaign: buys the cheapest affordable nodes of `layer` until nothing is affordable.
func _buy_cheapest(layer: String) -> void:
	while true:
		var cheapest: ExploitDef = null
		for node: ExploitDef in _content.exploits_in(layer):
			if _sim.can_buy_exploit(node.id) and (cheapest == null or node.cost < cheapest.cost):
				cheapest = node
		if cheapest == null:
			return
		_sim.buy_exploit(cheapest.id)
		_exploit_log.append(cheapest.id)


func _owned_kernel() -> int:
	return _state.kernel_modules.size()


func _reset() -> void:
	var gain: int = Prestige.perform(_sim, 0)
	if _prestige_at_s < 0.0:
		_prestige_at_s = _time_s
	_target = {}
	_purchase_log.append("%s prestige +%d ZD" % [_clock(_time_s), gain])
	while true:
		var best_id: String = ""
		var best_score: float = 0.0
		for node: ExploitDef in _content.exploits_in(ContentDB.LAYER_ZERO_DAY):
			if not _sim.can_buy_exploit(node.id):
				continue
			# Production gain per Zero-Day, net of the unspent bonus the purchase removes.
			var unit: float = _content.balance.get_float("production.zd_unit_bonus")
			var pool: float = 1.0 + _sim.totals().global_add + _state.zero_days * unit
			var preview: EffectTotals = _sim.totals().duplicate_totals()
			for effect: Dictionary in node.effects:
				Effects.apply(preview, effect)
			var factor: float = preview.global_mult / _sim.totals().global_mult
			factor *= 1.0 / preview.cost_mult_all * _sim.totals().cost_mult_all
			for rig_id: String in preview.gen_mult:
				factor *= (
					1.0
					+ (
						0.1
						* (
							preview.gen_multiplier(rig_id) / _sim.totals().gen_multiplier(rig_id)
							- 1.0
						)
					)
				)
			factor *= (pool - node.cost * unit) / pool
			var score: float = (factor - 1.0) / node.cost
			if score > best_score:
				best_score = score
				best_id = node.id
		if best_id.is_empty():
			break
		_sim.buy_exploit(best_id)
		_exploit_log.append(best_id)


func _run_idle(horizon_s: float) -> void:
	var interval_s: float = check_every_h * 3600.0
	var cap_s: float = _content.balance.get_float("offline.cap_hours") * 3600.0
	var efficiency: float = _content.balance.get_float("offline.efficiency")
	# First session: the player taps a little to get going, like a real first launch.
	for i: int in 30:
		_sim.tap()
	while _time_s < horizon_s:
		var session_end: float = _time_s + IDLE_SESSION_S
		while _time_s < session_end:
			_sim.tick(STEP_S)
			_time_s += STEP_S
			_next_evaluation_s = 0.0
			_buy_greedy(false)
			_track_milestones()
		var away_s: float = minf(interval_s - IDLE_SESSION_S, horizon_s - _time_s)
		if away_s <= 0.0:
			break
		Achievements.check(_sim)
		var gain: BigNum = _sim.rate().mul_float(minf(away_s, cap_s) * efficiency)
		_state.hashes.add_in_place(gain)
		_state.run_hashes.add_in_place(gain)
		_state.lifetime_hashes.add_in_place(gain)
		_time_s += away_s
		_track_milestones()
		_checkpoint()


func _buy_greedy(tapping: bool) -> void:
	for i: int in MAX_BUYS_PER_STEP:
		if _target.is_empty() or _time_s >= _next_evaluation_s:
			_target = _best_candidate(tapping)
			_next_evaluation_s = _time_s + REEVALUATE_EVERY_S
		if _target.is_empty():
			return
		if not _try_buy(_target):
			return
		_target = {}


func _try_buy(candidate: Dictionary) -> bool:
	var id: String = str(candidate["id"])
	var bought: bool
	if candidate["kind"] == "rig":
		bought = _sim.buy_generator(id, 1)
	else:
		bought = _sim.buy_upgrade(id)
	if bought:
		_purchase_log.append("%s %s %s" % [_clock(_time_s), candidate["kind"], id])
	return bought


## Candidate with the lowest (time to afford + payback time), or {} when nothing helps.
func _best_candidate(tapping: bool) -> Dictionary:
	var income: BigNum = _income(tapping)
	var best: Dictionary = {}
	var best_score: float = INF
	for gen: GeneratorDef in _content.generators:
		if not _sim.is_generator_revealed(gen.id):
			continue
		var cost: BigNum = _sim.generator_cost(gen.id, 1)
		var gain: BigNum = _sim.preview_rate([], gen.id, 1).sub(_sim.rate())
		var score: float = _score(cost, gain, income)
		if score < best_score:
			best_score = score
			best = {"kind": "rig", "id": gen.id}
	for upg: UpgradeDef in _content.upgrades:
		if upg.cost_currency != "hashes":
			continue
		if _sim.upgrade_status(upg.id) != Simulation.UpgradeStatus.AVAILABLE:
			continue
		var gain: BigNum = _sim.preview_rate(upg.effects).sub(_sim.rate())
		if tapping:
			var tap_gain: BigNum = _sim.preview_tap_value(upg.effects).sub(_sim.tap_value())
			gain.add_scaled_in_place(tap_gain, tap_rate)
		var score: float = _score(upg.cost, gain, income)
		if gain.is_zero() and upg.cost.le(_state.hashes.mul_float(0.1)):
			# Utility upgrades (overclock tuning): buy once they are cheap.
			score = 0.0
		if score < best_score:
			best_score = score
			best = {"kind": "upgrade", "id": upg.id}
	return best


func _score(cost: BigNum, gain: BigNum, income: BigNum) -> float:
	if gain.is_zero():
		return INF
	var payback: float = cost.div(gain).to_float()
	var missing: BigNum = cost.sub(_state.hashes)
	var wait: float = 0.0
	if not missing.is_zero():
		wait = INF if income.is_zero() else missing.div(income).to_float()
	return wait + payback


func _income(tapping: bool) -> BigNum:
	var income: BigNum = _sim.rate().copy()
	if tapping:
		income.add_scaled_in_place(_sim.tap_value(), tap_rate)
	return income


func _track_milestones() -> void:
	var total_owned: int = 0
	for gen: GeneratorDef in _content.generators:
		var owned: int = _state.owned(gen.id)
		total_owned += owned
		if owned > 0:
			_mark("tier_%d" % gen.tier)
	if total_owned >= 1:
		_mark("first_rig")
	if total_owned >= 3:
		_mark("three_rigs")
	Achievements.check(_sim)
	if not _state.run_hashes.ge(_content.balance.get_big("prestige.base")):
		return
	if _prestige_at_s < 0.0:
		_mark("first_prestige")
	else:
		_mark("second_run")


func _mark(milestone: String) -> void:
	if _reached.has(milestone):
		return
	if milestone.begins_with("tier_") or milestone.ends_with("rig") or milestone.ends_with("rigs"):
		if _prestige_at_s >= 0.0:
			return
	# The second run is timed from the reset.
	_reached[milestone] = _time_s - maxf(_prestige_at_s, 0.0)


func _checkpoint() -> void:
	var hashes: String = NumberFormat.format(_state.run_hashes)
	var rate: String = NumberFormat.format_rate(_sim.rate())
	_checkpoints.append("| %s | %s | %s |" % [_clock(_time_s), hashes, rate])


## Messages for every pacing target of this strategy that is missed.
func check_targets() -> PackedStringArray:
	var failures: PackedStringArray = []
	for target: Dictionary in _targets():
		if target.has("ratio_of") and not (prestige_cycle or campaign):
			continue
		var verdict: String = _verdict(target)
		if verdict != "ok":
			failures.append("%s: %s" % [target.get("id"), verdict])
	return failures


func _targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var raw: Variant = _content.balance.get_value("pacing.targets", [])
	if typeof(raw) != TYPE_ARRAY:
		return result
	for item: Variant in raw as Array:
		if typeof(item) != TYPE_DICTIONARY or (item as Dictionary).get("strategy") != strategy:
			continue
		if ((item as Dictionary).get("mode", "") == CAMPAIGN_MODE) == campaign:
			result.append(item as Dictionary)
	return result


func _verdict(target: Dictionary) -> String:
	var tolerance: float = _content.balance.get_float("pacing.tolerance", 0.25)
	var id: String = str(target.get("id"))
	if not _reached.has(id):
		return "not reached within %s" % _clock(hours * 3600.0)
	var actual: float = _reached[id]
	if target.has("ratio_of"):
		return _ratio_verdict(target, actual, tolerance)
	var low: float = 0.0
	var high: float = INF
	if target.has("target_s"):
		low = float(target["target_s"]) * (1.0 - tolerance)
		high = float(target["target_s"]) * (1.0 + tolerance)
	if target.has("min_s"):
		low = float(target["min_s"]) * (1.0 - tolerance)
	if target.has("max_s"):
		high = float(target["max_s"]) * (1.0 + tolerance)
	if actual < low:
		return "too early (%s, expected >= %s)" % [_clock(actual), _clock(low)]
	if actual > high:
		return "too late (%s, expected <= %s)" % [_clock(actual), _clock(high)]
	return "ok"


func _ratio_verdict(target: Dictionary, actual: float, tolerance: float) -> String:
	var base_id: String = str(target["ratio_of"])
	if not _reached.has(base_id):
		return "'%s' not reached" % base_id
	var ratio: float = actual / _reached[base_id]
	var wanted: float = float(target.get("target_ratio", 1.0))
	if absf(ratio - wanted) > wanted * tolerance:
		return "ratio %.2f, expected %.2f +/- %d%%" % [ratio, wanted, roundi(tolerance * 100)]
	return "ok"


## Markdown report.
func build_report() -> String:
	var lines: PackedStringArray = []
	lines.append("# Balance report: %s" % strategy)
	lines.append("")
	var detail: String = "tap rate %s/s" % tap_rate if strategy == "active" else ""
	if strategy == "idle_checker":
		detail = "check every %s h" % check_every_h
	lines.append("Horizon %s h. %s" % [hours, detail])
	lines.append("")
	lines.append("## Pacing targets")
	lines.append("")
	lines.append("| Milestone | Target | Actual | Verdict |")
	lines.append("|---|---|---|---|")
	for target: Dictionary in _targets():
		var id: String = str(target.get("id"))
		if target.has("ratio_of") and not (prestige_cycle or campaign):
			continue
		var actual: String = _clock(_reached[id]) if _reached.has(id) else "-"
		lines.append("| %s | %s | %s | %s |" % [id, _describe(target), actual, _verdict(target)])
	lines.append("")
	if prestige_cycle:
		lines.append("Exploits bought after the reset: %s" % ", ".join(_exploit_log))
		lines.append("")
	if campaign:
		lines.append("## Runs")
		lines.append("")
		lines.append("| Run | Reset at | Length | Gain | Cycle |")
		lines.append("|---|---|---|---|---|")
		lines.append_array(_runs)
		lines.append("")
	lines.append("## Rig tiers (first purchase)")
	lines.append("")
	lines.append("| Tier | Time |")
	lines.append("|---|---|")
	for tier: int in TRACKED_TIERS:
		var key: String = "tier_%d" % tier
		lines.append("| %d | %s |" % [tier, _clock(_reached[key]) if _reached.has(key) else "-"])
	lines.append("")
	lines.append("## Checkpoints")
	lines.append("")
	lines.append("| Time | Run hashes | Rate |")
	lines.append("|---|---|---|")
	lines.append_array(_checkpoints)
	lines.append("")
	lines.append("## Purchases (first 60 of %d)" % _purchase_log.size())
	lines.append("")
	for i: int in mini(60, _purchase_log.size()):
		lines.append("- %s" % _purchase_log[i])
	lines.append("")
	return "\n".join(lines)


func _describe(target: Dictionary) -> String:
	if target.has("ratio_of"):
		return "~%s x %s" % [target.get("target_ratio"), target["ratio_of"]]
	if target.has("target_s"):
		return "~%s" % _clock(float(target["target_s"]))
	var low: String = _clock(float(target["min_s"])) if target.has("min_s") else ""
	var high: String = _clock(float(target["max_s"])) if target.has("max_s") else ""
	if low.is_empty():
		return "< %s" % high
	return "%s - %s" % [low, high]


static func _clock(seconds: float) -> String:
	var total: int = int(seconds)
	if total >= 86400:
		return "%dd %02dh%02dm" % [total / 86400, (total % 86400) / 3600, (total % 3600) / 60]
	return "%02d:%02d:%02d" % [total / 3600, (total % 3600) / 60, total % 60]
