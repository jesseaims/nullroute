extends Node
## Local notifications (Phase 8.3) through the NullrouteNative extension (native/, built for
## iOS by tools/ci/build_native.sh). When the app goes to the background with the setting on,
## schedules what Reminders.plan returns; when it comes back, cancels everything. Without the
## extension (desktop, tests) or on its stub backend every call is a no-op.

signal permission_changed

const NATIVE_CLASS: StringName = &"NullrouteNative"
## NullrouteNative.backend_kind() of the iOS backend (native/src/backend.h).
const BACKEND_IOS: int = 1
## NullrouteNative.notification_permission() values (native/src/backend.h).
const PERMISSION_UNKNOWN: int = 0
const PERMISSION_GRANTED: int = 1
const PERMISSION_DENIED: int = 2
const DEBUG_TEST_ID: String = "debug_test"
const DEBUG_TEST_DELAY_S: float = 10.0

## Reminders scheduled at the last pause (for Diagnostics).
var last_scheduled: int = 0

var _available: bool = false
var _last_permission: int = PERMISSION_UNKNOWN
## Calls a NullrouteNative static method: (method: StringName, args: Array) -> Variant.
var _native_call: Callable = _call_extension
## Unix time when the pending debug test notification fires (0: none). schedule_reminders
## cancels everything when the app is paused, so it puts this one back.
var _debug_test_due_unix: float = 0.0


func _ready() -> void:
	_available = (
		ClassDB.class_exists(NATIVE_CLASS) and int(_native(&"backend_kind")) == BACKEND_IOS
	)
	if _available:
		_last_permission = permission()


## Tests only: routes native calls to `native_call` (method, args) -> Variant, or back to the
## extension when it is empty. Availability is re-checked through the new backend.
func use_backend_for_tests(native_call: Callable) -> void:
	_native_call = native_call if native_call.is_valid() else _call_extension
	_debug_test_due_unix = 0.0
	last_scheduled = 0
	_available = (native_call.is_valid() and int(_native(&"backend_kind")) == BACKEND_IOS)
	_last_permission = permission() if _available else PERMISSION_UNKNOWN


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			schedule_reminders()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			cancel_all()
			_check_permission()


## True on a device where notifications can be shown (the iOS extension is loaded).
func available() -> bool:
	return _available


## PERMISSION_* as last reported by the system.
func permission() -> int:
	if not _available:
		return PERMISSION_UNKNOWN
	return int(_native(&"notification_permission"))


## Shows the system permission prompt (only the first time; later the answer is remembered).
func request_permission() -> void:
	if _available:
		_native(&"request_notification_permission")


## Replaces the scheduled notifications with the current plan. Returns how many were scheduled.
func schedule_reminders() -> int:
	cancel_all()
	_reschedule_debug_test()
	if not _available or not GameService.settings.notifications:
		return 0
	var reminders: Array[Dictionary] = Reminders.plan(GameService.sim, SaveManager.now_unix())
	for reminder: Dictionary in reminders:
		var args: Dictionary = (reminder["args"] as Dictionary).duplicate()
		if args.has("target_key"):
			args["target"] = tr(str(args["target_key"]))
		_schedule(
			str(reminder["id"]),
			tr(str(reminder["title_key"])).format(args),
			tr(str(reminder["body_key"])).format(args),
			float(reminder["delay_s"])
		)
	last_scheduled = reminders.size()
	return last_scheduled


## Removes every pending and delivered notification of the app (the debug test included).
func cancel_all() -> void:
	if _available:
		_native(&"cancel_notifications")


## Debug builds: one notification in a few seconds, to try it from the home screen.
func debug_test() -> void:
	if not _available:
		return
	request_permission()
	_debug_test_due_unix = Time.get_unix_time_from_system() + DEBUG_TEST_DELAY_S
	_schedule_debug_test(DEBUG_TEST_DELAY_S)


## One line for Diagnostics.
func debug_line() -> String:
	if not _available:
		return "notifications: unavailable (no iOS extension)"
	return (
		"notifications: %s  permission %d  scheduled at last pause %d"
		% ["on" if GameService.settings.notifications else "off", permission(), last_scheduled]
	)


func _schedule(id: String, title: String, body: String, delay_s: float) -> void:
	_native(&"schedule_notification", [id, title, body, delay_s])


func _schedule_debug_test(delay_s: float) -> void:
	_schedule(DEBUG_TEST_ID, tr("NOTIF_TEST_TITLE"), tr("NOTIF_TEST_BODY"), delay_s)


## Puts the debug test back after a cancel, with the time it has left, if it has not fired yet.
func _reschedule_debug_test() -> void:
	if not _available or _debug_test_due_unix <= 0.0:
		return
	var left: float = _debug_test_due_unix - Time.get_unix_time_from_system()
	if left <= 0.0:
		_debug_test_due_unix = 0.0
		return
	_schedule_debug_test(left)


func _check_permission() -> void:
	if not _available:
		return
	var current: int = permission()
	if current != _last_permission:
		_last_permission = current
		permission_changed.emit()


func _native(method: StringName, args: Array = []) -> Variant:
	return _native_call.call(method, args)


func _call_extension(method: StringName, args: Array) -> Variant:
	return ClassDB.callv(&"class_call_static", [NATIVE_CLASS, method] + args)
