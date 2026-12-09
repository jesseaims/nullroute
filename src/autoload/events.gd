extends Node
## Signal bus: core state changes flow up to the UI through these signals.

@warning_ignore("unused_signal")
signal state_replaced
@warning_ignore("unused_signal")
signal tapped(amount: BigNum)
@warning_ignore("unused_signal")
signal generator_bought(rig_id: String, quantity: int)
@warning_ignore("unused_signal")
signal upgrade_bought(upgrade_id: String)
@warning_ignore("unused_signal")
signal overclock_activated
## Offline progress applied on launch or resume (see Offline.compute for the report keys).
@warning_ignore("unused_signal")
signal offline_progress(report: Dictionary)
@warning_ignore("unused_signal")
signal save_written(reason: String)
@warning_ignore("unused_signal")
signal save_failed(message: String)
## Every save file failed to load; autosave is blocked until the player chooses what to do.
@warning_ignore("unused_signal")
signal save_load_failed(report: Dictionary)
## The save was recovered from a backup instead of save.json.
@warning_ignore("unused_signal")
signal save_recovered(source: String)
@warning_ignore("unused_signal")
signal backup_reminder_due
## A tab became available (Disclosure.TAB_*).
@warning_ignore("unused_signal")
signal tab_unlocked(tab: String)
## A rig was revealed in the list for the first time.
@warning_ignore("unused_signal")
signal rig_revealed(rig_id: String)
## A line was added to GameService.console (see ConsoleLog.add for the entry keys).
@warning_ignore("unused_signal")
signal console_line(entry: Dictionary)

# Phase 4: meta systems.
@warning_ignore("unused_signal")
signal badge_unlocked(badge_id: String)
@warning_ignore("unused_signal")
signal exploit_bought(exploit_id: String)
## Emitted once per run when a reset would grant at least one Zero-Day.
@warning_ignore("unused_signal")
signal prestige_ready
@warning_ignore("unused_signal")
signal prestiged(zero_days: int)
## The intrusion event icon appeared (see EventDirector.active).
@warning_ignore("unused_signal")
signal intrusion_spawned(event: Dictionary)
@warning_ignore("unused_signal")
signal intrusion_expired
## Report from EventDirector.catch_event.
@warning_ignore("unused_signal")
signal intrusion_caught(report: Dictionary)
@warning_ignore("unused_signal")
signal settings_changed
