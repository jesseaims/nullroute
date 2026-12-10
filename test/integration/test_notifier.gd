extends GutTest
## Without the native extension (desktop, CI) the Notifier is a silent no-op.

var _saved: GameSettings


func before_each() -> void:
	_saved = GameService.settings


func after_each() -> void:
	GameService.settings = _saved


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
