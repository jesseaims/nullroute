extends GutTest


func test_keeps_last_lines() -> void:
	var log := ConsoleLog.new(3)
	for i: int in 5:
		log.add("LINE", {"n": i})
	assert_eq(log.entries().size(), 3)
	assert_eq(int((log.entries()[0]["args"] as Dictionary)["n"]), 2)
	assert_eq(log.last_serial(), 5)


func test_entry_fields_and_clear() -> void:
	var log := ConsoleLog.new()
	var entry: Dictionary = log.add("KEY", {}, ConsoleLog.KIND_SUCCESS)
	assert_eq(entry["kind"], ConsoleLog.KIND_SUCCESS)
	assert_eq(log.capacity, ConsoleLog.DEFAULT_CAPACITY)
	log.clear()
	assert_true(log.entries().is_empty())
	assert_eq(log.last_serial(), 1, "serial keeps increasing")
