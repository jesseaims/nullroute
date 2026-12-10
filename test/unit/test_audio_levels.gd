extends GutTest


func test_to_db_curve() -> void:
	assert_eq(AudioLevels.to_db(0.0), AudioLevels.SILENT_DB)
	assert_eq(AudioLevels.to_db(-1.0), AudioLevels.SILENT_DB)
	assert_almost_eq(AudioLevels.to_db(1.0), 0.0, 0.001)
	assert_almost_eq(AudioLevels.to_db(2.0), 0.0, 0.001, "levels clamp to 1")
	assert_almost_eq(AudioLevels.to_db(0.5), linear_to_db(0.25), 0.001, "squared curve")
	assert_lt(AudioLevels.to_db(0.2), AudioLevels.to_db(0.4))
	assert_gt(AudioLevels.to_db(0.001), AudioLevels.SILENT_DB - 0.001)


func test_bus_volumes() -> void:
	var settings := GameSettings.new()
	settings.master_volume = 1.0
	settings.sfx_volume = 0.5
	settings.music_volume = 0.0
	var volumes: Dictionary[String, float] = AudioLevels.bus_volumes(settings)
	assert_eq(volumes.keys().size(), AudioLevels.BUSES.size())
	assert_almost_eq(volumes[AudioLevels.BUS_MASTER], 0.0, 0.001)
	assert_almost_eq(volumes[AudioLevels.BUS_SFX], AudioLevels.to_db(0.5), 0.001)
	assert_eq(volumes[AudioLevels.BUS_MUSIC], AudioLevels.SILENT_DB)
	assert_almost_eq(
		volumes[AudioLevels.BUS_UI], AudioLevels.to_db(0.5) + AudioLevels.UI_OFFSET_DB, 0.001
	)
	settings.muted = true
	settings.sfx_volume = 0.0
	volumes = AudioLevels.bus_volumes(settings)
	assert_eq(volumes[AudioLevels.BUS_MASTER], AudioLevels.SILENT_DB)
	assert_eq(volumes[AudioLevels.BUS_UI], AudioLevels.SILENT_DB, "UI follows a silent SFX")
