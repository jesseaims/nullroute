class_name Reminders
extends RefCounted
## Local notifications to schedule when the app goes to the background (Phase 8.3). Pure: the
## Notifier autoload translates the keys and hands the list to the native extension.
##   offline cap   when the offline buffer is full (Offline.cap_s), if anything is producing
##   operations    one per running operation, when it finishes
##   comeback      after notifications.comeback_h, unless the offline-cap one fires within
##                 notifications.merge_window_s of it (one message is enough)
## Anything due in less than notifications.min_delay_s is skipped.

const ID_OFFLINE_CAP: String = "offline_cap"
const ID_COMEBACK: String = "comeback"
const ID_OPERATION_PREFIX: String = "operation_"


## Returns [{id, delay_s, title_key, body_key, args}] in firing order.
static func plan(sim: Simulation, now_unix: int) -> Array[Dictionary]:
	var balance: Balance = sim.content.balance
	var min_delay: float = balance.get_float("notifications.min_delay_s")
	var reminders: Array[Dictionary] = []
	var producing: bool = not sim.idle_rate().is_zero()
	var cap_s: float = Offline.cap_s(balance, sim.totals())
	if producing and cap_s >= min_delay:
		var hours: String = str(roundi(cap_s / 3600.0))
		reminders.append(
			_reminder(ID_OFFLINE_CAP, cap_s, "NOTIF_CAP_TITLE", "NOTIF_CAP_BODY", {"cap": hours})
		)
	for i: int in sim.state.operations.size():
		var slot: Dictionary = sim.state.operations[i]
		var delay: float = float(Operations.remaining_s(slot, now_unix))
		var target: OperationDef = sim.content.operation(str(slot.get("target", "")))
		if delay < min_delay or target == null:
			continue
		var args: Dictionary = {"target_key": target.name_key}
		reminders.append(
			_reminder(ID_OPERATION_PREFIX + str(i), delay, "NOTIF_OP_TITLE", "NOTIF_OP_BODY", args)
		)
	var comeback_s: float = balance.get_float("notifications.comeback_h") * 3600.0
	var merge_s: float = balance.get_float("notifications.merge_window_s")
	if not producing or comeback_s > cap_s + merge_s:
		reminders.append(
			_reminder(ID_COMEBACK, comeback_s, "NOTIF_COMEBACK_TITLE", "NOTIF_COMEBACK_BODY", {})
		)
	reminders.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool: return float(a["delay_s"]) < float(b["delay_s"])
	)
	return reminders


static func _reminder(
	id: String, delay_s: float, title_key: String, body_key: String, args: Dictionary
) -> Dictionary:
	return {
		"id": id,
		"delay_s": delay_s,
		"title_key": title_key,
		"body_key": body_key,
		"args": args,
	}
