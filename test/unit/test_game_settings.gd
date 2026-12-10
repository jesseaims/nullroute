extends GutTest


func test_round_trip() -> void:
	var settings := GameSettings.new()
	settings.language = "it"
	settings.number_format = "scientific"
	settings.text_size = "l"
	settings.reduce_motion = true
	settings.master_volume = 0.3
	settings.effects["rain"] = false
	settings.notifications = true
	var back: GameSettings = GameSettings.from_dict(
		JSON.parse_string(JSON.stringify(settings.to_dict()))
	)
	assert_eq(back.to_dict(), settings.to_dict())


func test_invalid_values_keep_defaults() -> void:
	var back: GameSettings = (
		GameSettings
		. from_dict(
			{
				"language": "klingon",
				"text_size": 3,
				"reduce_motion": "yes",
				"master_volume": 7,
				"sfx_volume": -1,
				"effects": {"rain": "no", "glitch": false},
			}
		)
	)
	assert_eq(back.language, "auto")
	assert_eq(back.text_size, "m")
	assert_false(back.reduce_motion)
	assert_eq(back.master_volume, 1.0, "clamped")
	assert_eq(back.sfx_volume, 0.0, "clamped")
	assert_true(back.effects["rain"])
	assert_false(back.effects["glitch"])
	assert_eq(GameSettings.from_dict(null).to_dict(), GameSettings.new().to_dict())


func test_resolved_language_and_number_mode() -> void:
	var settings := GameSettings.new()
	assert_eq(settings.resolved_language("it"), "it")
	assert_eq(settings.resolved_language("de"), "en")
	settings.language = "en"
	assert_eq(settings.resolved_language("it"), "en")
	settings.number_format = "engineering"
	assert_eq(settings.number_mode(), NumberFormat.Mode.ENGINEERING)


func test_cycle() -> void:
	assert_eq(GameSettings.cycle(GameSettings.TEXT_SIZES, "m"), "l")
	assert_eq(GameSettings.cycle(GameSettings.TEXT_SIZES, "l"), "s")
	assert_eq(GameSettings.cycle(GameSettings.TEXT_SIZES, "bogus"), "s")


func test_effects_follow_toggles_and_crt_intensity() -> void:
	var settings := GameSettings.new()
	for effect: String in GameSettings.EFFECTS:
		assert_true(settings.effect_active(effect), "%s is on by default" % effect)
	assert_true(settings.crt_enabled())
	settings.effects["chromatic"] = false
	assert_false(settings.effect_active("chromatic"))
	settings.crt_intensity = 0.0
	assert_false(settings.crt_enabled())
	for effect: String in ["scanlines", "curvature", "flicker"]:
		assert_false(settings.effect_active(effect), "%s needs the CRT overlay" % effect)
	assert_true(settings.effect_active("glitch"), "glitch flashes do not need the CRT")
	assert_true(settings.effect_active("rain"))
	assert_false(settings.effect_active("unknown"))


func test_reduce_motion_stops_motion_effects() -> void:
	var settings := GameSettings.new()
	settings.reduce_motion = true
	assert_false(settings.effect_active("flicker"))
	assert_false(settings.effect_active("glitch"))
	assert_false(settings.effect_active("rain"))
	assert_true(settings.effect_active("scanlines"))
	assert_false(settings.motion_enabled())
	assert_true(settings.animated_shaders())


func test_battery_saver_stops_animation_and_caps_fps() -> void:
	var settings := GameSettings.new()
	assert_eq(settings.target_fps(), GameSettings.FPS_NORMAL)
	settings.battery_saver = true
	assert_eq(settings.target_fps(), GameSettings.FPS_BATTERY_SAVER)
	assert_false(settings.animated_shaders())
	assert_false(settings.effect_active("flicker"))
	assert_false(settings.effect_active("rain"))
	assert_true(settings.effect_active("glitch"))
	assert_true(settings.motion_enabled())
	assert_true(settings.low_processor_mode())


func test_low_processor_mode_when_nothing_animates() -> void:
	var settings := GameSettings.new()
	assert_false(settings.low_processor_mode(), "CRT noise and rain animate by default")
	settings.crt_intensity = 0.0
	assert_false(settings.low_processor_mode(), "the rain still animates")
	settings.effects["rain"] = false
	assert_true(settings.low_processor_mode())
	settings.effects["rain"] = true
	settings.reduce_motion = true
	assert_true(settings.low_processor_mode(), "Reduce Motion stops the rain")


func test_notifications_are_off_by_default() -> void:
	assert_false(GameSettings.new().notifications)
	assert_false(GameSettings.from_dict({"notifications": "yes"}).notifications)
	assert_true(GameSettings.from_dict({"notifications": true}).notifications)


func test_app_icon_round_trip_and_validation() -> void:
	assert_eq(GameSettings.new().app_icon, "", "the default icon until one is chosen")
	var settings := GameSettings.new()
	settings.app_icon = "amber_crt"
	assert_eq(GameSettings.from_dict(settings.to_dict()).app_icon, "amber_crt")
	for bad: Variant in ["Amber", "../x", "1st", 7]:
		var data: Dictionary = settings.to_dict()
		data["app_icon"] = bad
		assert_eq(GameSettings.from_dict(data).app_icon, "", str(bad))
