class_name BackupReminder
extends RefCounted
## "Back up your save" banner logic for the free-Apple-ID sideload (the app expires every 7 days).
##
## Shown on app start when the last export (or the first launch, if never exported) is older than
## features.backup_reminder_days. Dismissing hides it until the next export goes stale again;
## snoozing hides it for a while. Disable it with features.backup_reminder = false.

const FLAG_LAST_EXPORT: String = "last_export_unix"
const FLAG_FIRST_LAUNCH: String = "first_launch_unix"
const FLAG_SNOOZED_UNTIL: String = "backup_reminder_snoozed_until"
const FLAG_DISMISSED_FOR: String = "backup_reminder_dismissed_for"


## True when the banner should be shown at `now_unix`.
static func should_show(flags: Dictionary, now_unix: int, balance: Balance) -> bool:
	if not balance.get_bool("features.backup_reminder", false):
		return false
	var reference: int = _reference(flags)
	if reference <= 0:
		return false
	if int(flags.get(FLAG_SNOOZED_UNTIL, 0)) > now_unix:
		return false
	if int(flags.get(FLAG_DISMISSED_FOR, -1)) == reference:
		return false
	var max_age_s: float = balance.get_float("features.backup_reminder_days") * 86400.0
	return now_unix - reference >= max_age_s


## Records the first launch (only once).
static func record_first_launch(flags: Dictionary, now_unix: int) -> void:
	if not flags.has(FLAG_FIRST_LAUNCH):
		flags[FLAG_FIRST_LAUNCH] = now_unix


## Records a successful export.
static func record_export(flags: Dictionary, now_unix: int) -> void:
	flags[FLAG_LAST_EXPORT] = now_unix


## Hides the banner until a new export goes stale.
static func dismiss(flags: Dictionary) -> void:
	flags[FLAG_DISMISSED_FOR] = _reference(flags)


## Hides the banner for `hours`.
static func snooze(flags: Dictionary, now_unix: int, hours: float) -> void:
	flags[FLAG_SNOOZED_UNTIL] = now_unix + int(hours * 3600.0)


static func _reference(flags: Dictionary) -> int:
	if flags.has(FLAG_LAST_EXPORT):
		return int(flags[FLAG_LAST_EXPORT])
	return int(flags.get(FLAG_FIRST_LAUNCH, 0))
