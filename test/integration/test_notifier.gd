extends GutTest
## Without the native extension (desktop, CI) the Notifier is a silent no-op. With a fake iOS
## backend, pausing the app must not lose the DIAG test notification.

var _saved: GameSettings
## [method, args] of every call the Notifier made to the fake backend.
var _calls: Array[Array] = []


func before_each() -> void:
	_saved = GameService.settings
	_calls.clear()


func after_each() -> void:
	GameService.settings = _saved
	Notifier.use_backend_for_tests(Callable())


func test_unavailable_without_the_extension() -> void:
	assert_false(ClassDB.class_exists(Notifier.NATIVE_CLASS))
	assert_false(Notifier.available())
	assert_eq(Notifier.permission(), Notifier.PERMISSION_UNKNOWN)
	assert_string_contains(Notifier.debug_line(), "unavailable")


func test_scheduling_is_a_no_op() -> void:
	var settings := GameSettings.new()
	settings.notifications = true
	GameService.settings = settings
	assert_eq(Notifier.schedule_reminders(), 0)
	Notifier.request_permission()
	Notifier.debug_test()
	Notifier.cancel_all()
	Notifier.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	Notifier.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert_eq(Notifier.last_scheduled, 0)


func test_pause_keeps_the_debug_test_notification() -> void:
	var settings := GameSettings.new()
	settings.notifications = false
	GameService.settings = settings
	Notifier.use_backend_for_tests(_fake_ios)
	assert_true(Notifier.available())
	Notifier.debug_test()
	Notifier.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var last_cancel: int = _last_index_of(&"cancel_notifications")
	assert_gt(last_cancel, -1, "pausing cancels the old reminders")
	var after: Array[Array] = _calls.slice(last_cancel + 1)
	var tests: Array[Array] = after.filter(_is_debug_test_schedule)
	assert_eq(tests.size(), 1, "the debug test is scheduled again after the cancel")
	if tests.size() == 1:
		var delay_s: float = float((tests[0][1] as Array)[3])
		assert_gt(delay_s, 0.0)
		assert_true(delay_s <= Notifier.DEBUG_TEST_DELAY_S)


func test_reminders_after_pause_without_a_debug_test() -> void:
	var settings := GameSettings.new()
	settings.notifications = false
	GameService.settings = settings
	Notifier.use_backend_for_tests(_fake_ios)
	Notifier.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_eq(_calls.filter(_is_debug_test_schedule).size(), 0)
	assert_eq(Notifier.last_scheduled, 0)


func _fake_ios(method: StringName, args: Array) -> Variant:
	_calls.append([method, args])
	match method:
		&"backend_kind":
			return Notifier.BACKEND_IOS
		&"notification_permission":
			return Notifier.PERMISSION_GRANTED
	return null


func _last_index_of(method: StringName) -> int:
	for i: int in range(_calls.size() - 1, -1, -1):
		if _calls[i][0] == method:
			return i
	return -1


func _is_debug_test_schedule(call: Array) -> bool:
	return (
		call[0] == &"schedule_notification" and str((call[1] as Array)[0]) == Notifier.DEBUG_TEST_ID
	)
