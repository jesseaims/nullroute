extends GutTest


func test_levels() -> void:
	var normal: Dictionary = HapticPatterns.pattern(HapticPatterns.SUCCESS, "normal")
	var low: Dictionary = HapticPatterns.pattern(HapticPatterns.SUCCESS, "low")
	assert_gt(int(normal["duration_ms"]), 0)
	assert_eq(int(low["duration_ms"]), int(normal["duration_ms"]))
	assert_almost_eq(
		float(low["amplitude"]), float(normal["amplitude"]) * HapticPatterns.LOW_SCALE, 0.0001
	)
	assert_eq(HapticPatterns.pattern(HapticPatterns.SUCCESS, "off"), {})
	assert_eq(HapticPatterns.pattern("nope", "normal"), {})


func test_every_preset_is_valid() -> void:
	for preset: String in HapticPatterns.PRESETS:
		var played: Dictionary = HapticPatterns.pattern(preset, "normal")
		assert_between(float(played["amplitude"]), 0.01, 1.0, preset)
		assert_gt(HapticPatterns.max_per_s(preset), 0.0)
	assert_lt(
		HapticPatterns.pattern(HapticPatterns.TICK, "normal")["duration_ms"],
		HapticPatterns.pattern(HapticPatterns.HEAVY, "normal")["duration_ms"]
	)
	assert_eq(HapticPatterns.max_per_s("nope"), 0.0)
