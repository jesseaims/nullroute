extends GutTest


func test_parse_args() -> void:
	var args := PackedStringArray(["--strategy=idle_checker", "--hours=48", "--assert", "stray"])
	var options: Dictionary = BalanceSim.parse_args(args)
	assert_eq(options.get("strategy"), "idle_checker")
	assert_eq(options.get("hours"), "48")
	assert_eq(options.get("assert"), true)
	assert_false(options.has("stray"))


func test_clock_format() -> void:
	assert_eq(BalanceSim._clock(75.0), "00:01:15")
	assert_eq(BalanceSim._clock(3661.0), "01:01:01")
	assert_eq(BalanceSim._clock(90000.0), "1d 01h00m")


func test_real_data_has_pacing_targets() -> void:
	var db: ContentDB = ContentDB.load_from_dir("res://data")
	var targets: Variant = db.balance.get_value("pacing.targets")
	assert_eq(typeof(targets), TYPE_ARRAY)
	assert_gt((targets as Array).size(), 0)
