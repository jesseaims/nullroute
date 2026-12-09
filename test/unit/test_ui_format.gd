extends GutTest
# UiFormat runs in the current locale; these tests pin it to English.

var _old_locale: String


func before_each() -> void:
	_old_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")


func after_each() -> void:
	TranslationServer.set_locale(_old_locale)


func test_console_line_formats_keys_numbers_and_durations() -> void:
	var entry: Dictionary = {
		"key": "LOG_OFFLINE", "args": {"gain": BigNum.from_float(1234567.0), "time_s": 3600.0}
	}
	assert_eq(UiFormat.console_line(entry), "while you were away (1:00:00): +1.23M hashes")
	var bought: Dictionary = {
		"key": "LOG_BOUGHT_RIG", "args": {"qty": 3, "rig_key": "GEN_BURNER_LAPTOP_NAME"}
	}
	assert_eq(UiFormat.console_line(bought), "acquired 3x Burner Laptop")


func test_italian_separator() -> void:
	TranslationServer.set_locale("it")
	assert_eq(UiFormat.big(BigNum.from_float(4350.0)), "4,35K")
	assert_eq(UiFormat.duration(90000.0), "1g 01h")


func test_upgrade_description_fills_rig() -> void:
	var content: ContentDB = GameService.content
	var def: UpgradeDef = content.upgrade("burner_laptop_t1")
	assert_eq(UiFormat.upgrade_description(def, content), "Doubles the output of Burner Laptop.")


func test_requirements_show_progress() -> void:
	var state := GameState.new()
	state.generators["burner_laptop"] = 4
	var sim := Simulation.new(GameService.content, state)
	var def: UpgradeDef = GameService.content.upgrade("burner_laptop_t2")
	assert_eq(UiFormat.requirements(def, sim), PackedStringArray(["10x Burner Laptop (4/10)"]))
