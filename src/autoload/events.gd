extends Node
## Signal bus: core state changes flow up to the UI through these signals.

@warning_ignore("unused_signal")
signal state_replaced
@warning_ignore("unused_signal")
signal tapped(amount: BigNum)
## `automatic` is true for Cron jobs purchases (no sound or haptics for those).
@warning_ignore("unused_signal")
signal generator_bought(rig_id: String, quantity: int, automatic: bool)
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
## Prestige layer 2: the first time a Singularity becomes available, and the reset itself.
@warning_ignore("unused_signal")
signal singularity_ready
@warning_ignore("unused_signal")
signal singularity_performed(kernel_fragments: int)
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

# Phase 5: Operations, Black Market, story.
@warning_ignore("unused_signal")
signal operation_started(target_id: String, tier: int)
## An operation reached its end time (once per operation; it still waits to be collected).
@warning_ignore("unused_signal")
signal operation_finished(target_id: String)
## Report from Operations.collect, plus "target".
@warning_ignore("unused_signal")
signal operation_collected(report: Dictionary)
@warning_ignore("unused_signal")
signal market_item_bought(item_id: String)
## The equipped theme changed (purchase, equip or loot unlock).
@warning_ignore("unused_signal")
signal theme_changed
## A theme became owned through loot fragments.
@warning_ignore("unused_signal")
signal theme_unlocked(theme_id: String)
## Black Market "try": show `theme_id` for a few seconds without owning it.
@warning_ignore("unused_signal")
signal theme_preview_requested(theme_id: String)

# Phase 6: polish.
## A purchase took a rig past one of its milestones (`count` = milestones reached now).
@warning_ignore("unused_signal")
signal milestone_reached(rig_id: String, count: int)
## A player action could not be done (warning sound and haptic).
@warning_ignore("unused_signal")
signal action_failed

## A season started or ended (season_id is "" when none runs).
@warning_ignore("unused_signal")
signal season_changed(season_id: String)
