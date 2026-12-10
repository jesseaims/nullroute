extends GutTest
## Without the native extension (desktop, CI) the Notifier is a silent no-op. With a fake iOS
## backend, a pause must never remove an id it schedules (the system may run the two calls
## in either order) and must leave the DIAG test notification alone.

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


func test_pause_leaves_the_debug_test_notification_alone() -> void:
	_use_fake(true)
	Notifier.debug_test()
	Notifier.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_eq(_count(&"cancel_notifications"), 0, "a pause never cancels everything")
	assert_false(_cancelled_one(Notifier.DEBUG_TEST_ID))
	var tests: Array[Array] = _calls.filter(_is_debug_test_schedule)
	assert_eq(tests.size(), 1)


func test_pause_never_removes_an_id_it_schedules() -> void:
	_use_fake(true)
	Notifier.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_gt(Notifier.last_scheduled, 0, "a fresh game plans at least the comeback reminder")
	Notifier.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	for id: String in _scheduled_ids():
		assert_false(_cancelled_one(id), "%s is replaced, not removed" % id)


func test_pause_with_the_setting_off_removes_the_old_reminders() -> void:
	_use_fake(true)
	Notifier.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var ids: PackedStringArray = _scheduled_ids()
	GameService.settings.notifications = false
	_calls.clear()
	Notifier.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_eq(Notifier.last_scheduled, 0)
	assert_eq(_scheduled_ids().size(), 0)
	for id: String in ids:
		assert_true(_cancelled_one(id), "%s is removed" % id)


func test_resume_cancels_everything() -> void:
	_use_fake(true)
	Notifier.debug_test()
	Notifier.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert_eq(_count(&"cancel_notifications"), 1)


func test_debug_line_reports_pending_and_refused() -> void:
	_use_fake(false)
	assert_string_contains(Notifier.debug_line(), "pending 0  refused 0")


func _use_fake(notifications: bool) -> void:
	var settings := GameSettings.new()
	settings.notifications = notifications
	GameService.settings = settings
	Notifier.use_backend_for_tests(_fake_ios)
	assert_true(Notifier.available())
	_calls.clear()


func _fake_ios(method: StringName, args: Array) -> Variant:
	_calls.append([method, args])
	match method:
		&"backend_kind":
			return Notifier.BACKEND_IOS
		&"notification_permission":
			return Notifier.PERMISSION_GRANTED
		&"pending_count", &"failed_count":
			return 0
	return null


func _count(method: StringName) -> int:
	return _calls.filter(func(call: Array) -> bool: return call[0] == method).size()


func _cancelled_one(id: String) -> bool:
	for call: Array in _calls:
		if call[0] == &"cancel_notification" and str((call[1] as Array)[0]) == id:
			return true
	return false


func _scheduled_ids() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for call: Array in _calls:
		var id: String = str((call[1] as Array)[0]) if call[0] == &"schedule_notification" else ""
		if not id.is_empty() and id != Notifier.DEBUG_TEST_ID and not ids.has(id):
			ids.append(id)
	return ids


func _is_debug_test_schedule(call: Array) -> bool:
	return (
		call[0] == &"schedule_notification" and str((call[1] as Array)[0]) == Notifier.DEBUG_TEST_ID
	)
