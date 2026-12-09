class_name DiagLogger
extends Logger
## Keeps the last MAX_LINES engine/script log lines in memory for the Diagnostics panel.
## Loggers can be called from any thread, so access is guarded by a mutex.

const MAX_LINES: int = 200

var _lines: PackedStringArray = []
var _mutex: Mutex = Mutex.new()


func _log_message(message: String, error: bool) -> void:
	_append(("[stderr] " if error else "") + message.strip_edges(false, true))


func _log_error(
	function: String,
	file: String,
	line: int,
	code: String,
	rationale: String,
	_editor_notify: bool,
	error_type: int,
	_script_backtraces: Array[ScriptBacktrace]
) -> void:
	var kind: String = "WARNING" if error_type == ERROR_TYPE_WARNING else "ERROR"
	var text: String = rationale if not rationale.is_empty() else code
	_append("%s: %s (%s:%d %s)" % [kind, text, file.get_file(), line, function])


## Copy of the buffered lines, oldest first.
func lines() -> PackedStringArray:
	_mutex.lock()
	var copy: PackedStringArray = _lines.duplicate()
	_mutex.unlock()
	return copy


func _append(text: String) -> void:
	_mutex.lock()
	_lines.append(text)
	if _lines.size() > MAX_LINES:
		_lines = _lines.slice(_lines.size() - MAX_LINES)
	_mutex.unlock()
