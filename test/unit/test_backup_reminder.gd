extends GutTest

const DAY: int = 86400
const T0: int = 1765300000

var _balance: Balance


func before_each() -> void:
	_balance = TestContent.db().balance


func test_hidden_without_reference() -> void:
	assert_false(BackupReminder.should_show({}, T0 + 100 * DAY, _balance))


func test_shown_when_first_launch_is_old() -> void:
	var flags: Dictionary = {}
	BackupReminder.record_first_launch(flags, T0)
	BackupReminder.record_first_launch(flags, T0 + 3 * DAY)
	assert_eq(flags[BackupReminder.FLAG_FIRST_LAUNCH], T0, "recorded only once")
	assert_false(BackupReminder.should_show(flags, T0 + 4 * DAY, _balance))
	assert_true(BackupReminder.should_show(flags, T0 + 5 * DAY, _balance))


func test_export_resets_the_clock() -> void:
	var flags: Dictionary = {}
	BackupReminder.record_first_launch(flags, T0)
	BackupReminder.record_export(flags, T0 + 6 * DAY)
	assert_false(BackupReminder.should_show(flags, T0 + 10 * DAY, _balance))
	assert_true(BackupReminder.should_show(flags, T0 + 11 * DAY, _balance))


func test_dismiss_lasts_until_next_stale_export() -> void:
	var flags: Dictionary = {}
	BackupReminder.record_export(flags, T0)
	BackupReminder.dismiss(flags)
	assert_false(BackupReminder.should_show(flags, T0 + 30 * DAY, _balance))
	BackupReminder.record_export(flags, T0 + 31 * DAY)
	assert_true(BackupReminder.should_show(flags, T0 + 36 * DAY, _balance))


func test_snooze() -> void:
	var flags: Dictionary = {}
	BackupReminder.record_export(flags, T0)
	BackupReminder.snooze(flags, T0 + 10 * DAY, 24.0)
	assert_false(BackupReminder.should_show(flags, T0 + 10 * DAY + 3600, _balance))
	assert_true(BackupReminder.should_show(flags, T0 + 11 * DAY + 1, _balance))


func test_feature_flag_disables() -> void:
	var data: Dictionary = TestContent.BALANCE.duplicate(true)
	(data["features"] as Dictionary)["backup_reminder"] = false
	var flags: Dictionary = {}
	BackupReminder.record_export(flags, T0)
	assert_false(BackupReminder.should_show(flags, T0 + 100 * DAY, Balance.new(data)))
