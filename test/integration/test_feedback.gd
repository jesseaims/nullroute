extends GutTest
## Audio and Haptics autoloads: game events play sounds and haptics, throttled, and the bus
## volumes follow the settings.

var _settings_before: Dictionary
var _old_state: GameState


func before_each() -> void:
	_settings_before = GameService.settings.to_dict()
	_old_state = GameService.state
	GameService.replace_state(GameState.new())


func after_each() -> void:
	GameService.apply_settings(GameSettings.from_dict(_settings_before))
	GameService.replace_state(_old_state)


func _count(counts: Dictionary[String, int], key: String) -> int:
	return counts.get(key, 0)


func test_buses_exist() -> void:
	for bus: String in AudioLevels.BUSES:
		assert_gt(AudioServer.get_bus_index(bus), -1, bus)


func test_events_play_sounds() -> void:
	var before: int = _count(Audio.play_counts, Audio.MILESTONE)
	Events.milestone_reached.emit("burner_laptop", 1)
	assert_eq(_count(Audio.play_counts, Audio.MILESTONE), before + 1)
	var buys: int = _count(Audio.play_counts, Audio.BUY)
	Events.generator_bought.emit("burner_laptop", 1, true)
	assert_eq(_count(Audio.play_counts, Audio.BUY), buys, "Cron jobs purchases are silent")


func test_taps_are_throttled() -> void:
	var before: int = _count(Audio.play_counts, Audio.TAP)
	for i: int in 20:
		Events.tapped.emit(BigNum.one())
	var played: int = _count(Audio.play_counts, Audio.TAP) - before
	assert_between(played, 0, 1, "20 taps in the same instant play at most once")


func test_volumes_follow_settings() -> void:
	var settings := GameSettings.new()
	settings.music_volume = 0.0
	GameService.apply_settings(settings)
	var music: int = AudioServer.get_bus_index(AudioLevels.BUS_MUSIC)
	assert_eq(AudioServer.get_bus_volume_db(music), AudioLevels.SILENT_DB)
	assert_false(Audio.music_playing(), "silent music stops the players")
	settings = GameSettings.new()
	settings.music_volume = 1.0
	GameService.apply_settings(settings)
	assert_almost_eq(AudioServer.get_bus_volume_db(music), 0.0, 0.001)
	assert_true(Audio.music_playing())
	settings.muted = true
	GameService.apply_settings(GameSettings.from_dict(settings.to_dict()))
	var master: int = AudioServer.get_bus_index(AudioLevels.BUS_MASTER)
	assert_eq(AudioServer.get_bus_volume_db(master), AudioLevels.SILENT_DB)
	assert_false(Audio.music_playing())


func test_haptics_follow_the_setting() -> void:
	var settings := GameSettings.new()
	settings.haptics = "off"
	GameService.apply_settings(settings)
	var before: int = _count(Haptics.play_counts, HapticPatterns.HEAVY)
	Events.overclock_activated.emit()
	assert_eq(_count(Haptics.play_counts, HapticPatterns.HEAVY), before, "off plays nothing")
	settings = GameSettings.new()
	settings.haptics = "low"
	GameService.apply_settings(settings)
	assert_true(Haptics.play(HapticPatterns.WARNING))
	assert_almost_eq(
		float(Haptics.last_pattern["amplitude"]),
		float(HapticPatterns.pattern(HapticPatterns.WARNING, "low")["amplitude"]),
		0.0001
	)
	assert_false(Haptics.play(HapticPatterns.WARNING), "throttled right after")
	assert_false(Haptics.supported(), "desktop builds never vibrate")


func test_failed_purchase_warns() -> void:
	var before: int = _count(Audio.play_counts, Audio.ERROR)
	GameService.state.hashes = BigNum.zero()
	assert_false(GameService.buy_upgrade("no_such_upgrade"))
	assert_eq(_count(Audio.play_counts, Audio.ERROR), before + 1)


func test_buying_past_a_milestone_emits_it() -> void:
	var gen: GeneratorDef = GameService.content.generators[0]
	var first: int = gen.milestones[0]
	GameService.state.generators[gen.id] = first - 1
	GameService.state.hashes = BigNum.from_string("1e30")
	watch_signals(Events)
	assert_true(GameService.buy_generator(gen.id, 1))
	assert_signal_emitted_with_parameters(Events, "milestone_reached", [gen.id, 1])
