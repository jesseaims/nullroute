class_name StatsPane
extends VBoxContainer
## Lifetime and run statistics (brief 8.3, Stats & Badges).

var _lifetime: Label
var _run: Label


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	add_child(UiBuild.label("UI_STATS_LIFETIME", ThemeBuilder.HEADER_LABEL))
	_lifetime = UiBuild.label("")
	add_child(_lifetime)
	add_child(UiBuild.label("UI_STATS_RUN", ThemeBuilder.HEADER_LABEL))
	_run = UiBuild.label("")
	add_child(_run)


## Redraws every value.
func refresh() -> void:
	var state: GameState = GameService.state
	var content: ContentDB = GameService.content
	var unlocked: int = Achievements.unlocked_count(state, content)
	var bonus: float = GameService.sim.totals().global_add * 100.0
	var now: int = int(Time.get_unix_time_from_system())
	var run_age: float = (
		maxf(now - state.run_started_at_unix, 0) if state.run_started_at_unix > 0 else 0.0
	)
	var lifetime: PackedStringArray = [
		_line("UI_STAT_LIFETIME_HASHES", UiFormat.big(state.lifetime_hashes)),
		_line("UI_STAT_TAPS", str(state.taps_total)),
		_line("UI_STAT_PLAYTIME", UiFormat.duration(state.playtime_s)),
		_line("UI_STAT_PRESTIGES", str(state.prestiges)),
		_line("UI_STAT_ZERO_DAYS", str(state.zero_days)),
		_line("UI_STAT_SINGULARITIES", str(state.singularities)),
		_line("UI_STAT_KERNEL", "%d KF" % state.kernel_fragments),
		_line("UI_STAT_EVENTS", "%d / %d" % [state.events_caught, state.events_seen]),
		_line("UI_STAT_OFFLINE_MAX", UiFormat.duration(state.offline_hours_max * 3600.0)),
		_line("UI_STAT_BADGES", "%d / %d" % [unlocked, content.achievements.size()]),
		_line("UI_STAT_BONUS", "+%d%%" % roundi(bonus)),
	]
	var run: PackedStringArray = [
		_line("UI_STAT_RUN_HASHES", UiFormat.big(state.run_hashes)),
		_line("UI_STAT_RUN_TAPS", str(state.run_taps)),
		_line("UI_STAT_RUN_AGE", UiFormat.duration(run_age)),
		_line("UI_STAT_RATE", UiFormat.rate(GameService.sim.rate())),
		_line("UI_STAT_TAP_VALUE", UiFormat.big(GameService.sim.tap_value())),
	]
	_lifetime.text = "\n".join(lifetime)
	_run.text = "\n".join(run)


func _line(key: String, value: String) -> String:
	return tr(key).format({"value": value})
