class_name ConsoleLog
extends RefCounted
## The Terminal's scrolling log (brief 8.3: last 50 lines). Entries hold a translation key and
## its placeholder values, so the UI translates them in the current language.

const DEFAULT_CAPACITY: int = 50
const KIND_INFO: String = "info"
const KIND_SUCCESS: String = "success"
const KIND_WARNING: String = "warning"
## Story beats (typed out letter by letter in the Terminal).
const KIND_STORY: String = "story"

var capacity: int = DEFAULT_CAPACITY
var _entries: Array[Dictionary] = []
var _serial: int = 0


func _init(max_lines: int = DEFAULT_CAPACITY) -> void:
	capacity = maxi(max_lines, 1)


## Appends a line and drops the oldest beyond capacity. Returns the entry
## {"key", "args", "kind", "serial"}.
func add(key: String, args: Dictionary = {}, kind: String = KIND_INFO) -> Dictionary:
	_serial += 1
	var entry: Dictionary = {"key": key, "args": args, "kind": kind, "serial": _serial}
	_entries.append(entry)
	if _entries.size() > capacity:
		_entries.remove_at(0)
	return entry


## Lines, oldest first.
func entries() -> Array[Dictionary]:
	return _entries


## Serial of the newest line (0 when empty); lets the UI redraw only on change.
func last_serial() -> int:
	return _serial


## Removes every line.
func clear() -> void:
	_entries.clear()
