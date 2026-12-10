extends Node
## Haptics glue (brief 9.3): plays HapticPatterns presets with Input.vibrate_handheld, scaled by
## the Settings level and throttled per preset. Vibrates only on mobile builds; elsewhere it
## counts the plays (Diagnostics and tests) and does nothing else.
## Taps are not hooked here: the Terminal plays TICK for manual taps only, not for auto-taps.

## Plays per preset since start.
var play_counts: Dictionary[String, int] = {}
## The last pattern played ({"duration_ms", "amplitude"}).
var last_pattern: Dictionary = {}

var _limiters: Dictionary[String, RateLimiter] = {}
var _supported: bool = false


func _ready() -> void:
	_supported = OS.has_feature("mobile")
	for preset: String in HapticPatterns.PRESETS:
		_limiters[preset] = RateLimiter.new(HapticPatterns.max_per_s(preset))
	Events.generator_bought.connect(_on_generator_bought)
	Events.upgrade_bought.connect(func(_id: String) -> void: play(HapticPatterns.SUCCESS))
	Events.exploit_bought.connect(func(_id: String) -> void: play(HapticPatterns.SUCCESS))
	Events.market_item_bought.connect(func(_id: String) -> void: play(HapticPatterns.SUCCESS))
	Events.operation_collected.connect(
		func(_report: Dictionary) -> void: play(HapticPatterns.SUCCESS)
	)
	Events.intrusion_caught.connect(func(_report: Dictionary) -> void: play(HapticPatterns.SUCCESS))
	Events.milestone_reached.connect(
		func(_id: String, _count: int) -> void: play(HapticPatterns.HEAVY)
	)
	Events.overclock_activated.connect(func() -> void: play(HapticPatterns.HEAVY))
	Events.prestiged.connect(func(_zero_days: int) -> void: play(HapticPatterns.HEAVY))
	Events.singularity_performed.connect(func(_fragments: int) -> void: play(HapticPatterns.HEAVY))
	Events.action_failed.connect(func() -> void: play(HapticPatterns.WARNING))
	Events.intrusion_expired.connect(func() -> void: play(HapticPatterns.WARNING))


## Plays `preset` (HapticPatterns constant) at the Settings level. Returns true if it played.
func play(preset: String) -> bool:
	var pattern: Dictionary = HapticPatterns.pattern(preset, GameService.settings.haptics)
	if pattern.is_empty():
		return false
	if not _limiters[preset].allow(Time.get_ticks_msec() / 1000.0):
		return false
	last_pattern = pattern
	play_counts[preset] = play_counts.get(preset, 0) + 1
	if _supported:
		Input.vibrate_handheld(int(pattern["duration_ms"]), float(pattern["amplitude"]))
	return true


## True when this platform can vibrate.
func supported() -> bool:
	return _supported


func _on_generator_bought(_rig_id: String, _quantity: int, automatic: bool) -> void:
	if not automatic:
		play(HapticPatterns.SUCCESS)
