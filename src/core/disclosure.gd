class_name Disclosure
extends RefCounted
## Progressive disclosure (brief 4.14): which tabs exist and which one-time hints were shown.
## Unlocks are permanent and stored in GameState.flags, so they survive saves.

const TAB_TERMINAL: String = "terminal"
const TAB_RIGS: String = "rigs"
const TAB_UPGRADES: String = "upgrades"
const TAB_OPS: String = "ops"
const TAB_EXPLOITS: String = "exploits"
const TAB_MORE: String = "more"
## Display order of the tabs.
const TAB_ORDER: PackedStringArray = [
	TAB_TERMINAL, TAB_RIGS, TAB_UPGRADES, TAB_OPS, TAB_EXPLOITS, TAB_MORE
]

const FLAG_TABS: String = "tabs_unlocked"
const FLAG_HINTS: String = "hints_seen"
const FLAG_BOOT_DONE: String = "boot_done"


## Unlocked tabs in display order (the Terminal always exists).
static func unlocked_tabs(state: GameState) -> PackedStringArray:
	var stored: PackedStringArray = _strings(state.flags.get(FLAG_TABS, []))
	var result: PackedStringArray = []
	for tab: String in TAB_ORDER:
		if tab == TAB_TERMINAL or stored.has(tab):
			result.append(tab)
	return result


## True when `tab` is unlocked.
static func is_unlocked(state: GameState, tab: String) -> bool:
	return unlocked_tabs(state).has(tab)


## Unlocks every tab whose condition now holds. Returns the newly unlocked tabs in order.
static func update(state: GameState, balance: Balance) -> PackedStringArray:
	var newly: PackedStringArray = []
	var stored: PackedStringArray = _strings(state.flags.get(FLAG_TABS, []))
	for tab: String in TAB_ORDER:
		if tab == TAB_TERMINAL or stored.has(tab) or not _condition_met(state, balance, tab):
			continue
		stored.append(tab)
		newly.append(tab)
	if not newly.is_empty():
		state.flags[FLAG_TABS] = Array(stored)
	return newly


## True when the one-time hint `hint_id` was already shown.
static func hint_seen(state: GameState, hint_id: String) -> bool:
	return _strings(state.flags.get(FLAG_HINTS, [])).has(hint_id)


## Records that the hint `hint_id` was shown.
static func mark_hint(state: GameState, hint_id: String) -> void:
	var seen: PackedStringArray = _strings(state.flags.get(FLAG_HINTS, []))
	if not seen.has(hint_id):
		seen.append(hint_id)
		state.flags[FLAG_HINTS] = Array(seen)


## True once the first-launch boot sequence was played (or skipped).
static func boot_done(state: GameState) -> bool:
	return bool(state.flags.get(FLAG_BOOT_DONE, false))


## Records that the boot sequence finished.
static func mark_boot_done(state: GameState) -> void:
	state.flags[FLAG_BOOT_DONE] = true


static func _condition_met(state: GameState, balance: Balance, tab: String) -> bool:
	match tab:
		TAB_RIGS:
			var needed: float = balance.get_float("ui.unlock_rigs_lifetime_hashes")
			return state.lifetime_hashes.ge(BigNum.from_float(needed))
		TAB_UPGRADES:
			var rigs: int = 0
			for rig_id: String in state.generators:
				rigs += state.generators[rig_id]
			return rigs >= int(balance.get_float("ui.unlock_upgrades_rigs_owned"))
		TAB_OPS:
			return state.lifetime_hashes.ge(balance.get_big("operations.unlock_lifetime_hashes"))
		TAB_EXPLOITS:
			return state.prestiges > 0 or bool(state.flags.get(Prestige.FLAG_EVER_READY, false))
		TAB_MORE:
			return not state.achievements.is_empty()
	return false


static func _strings(value: Variant) -> PackedStringArray:
	var result: PackedStringArray = []
	if typeof(value) == TYPE_ARRAY or typeof(value) == TYPE_PACKED_STRING_ARRAY:
		for item: Variant in value:
			result.append(str(item))
	return result
