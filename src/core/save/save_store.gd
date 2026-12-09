class_name SaveStore
extends RefCounted
## Save files on disk: atomic writes, rotating backups, ordered recovery.
##
## write(): text -> save.tmp, read back and verify, then rotate save.json -> save.bak1 -> bak2
## -> bak3 and rename save.tmp -> save.json. A crash at any point leaves a loadable file.
## load_first_valid(): tries save.json, save.tmp, save.bak1..3 in order and never deletes or
## rewrites anything, so a failed load can always be retried or recovered by hand.

const SAVE_FILE: String = "save.json"
const TMP_FILE: String = "save.tmp"
const BACKUP_COUNT: int = 3
const PRE_IMPORT_FILE: String = "save.pre_import.json"
const EXPORT_FILE: String = "nullroute_export.txt"

var dir_path: String


func _init(directory: String) -> void:
	dir_path = directory


## Atomically replaces the save with `text` (which must be valid JSON). Returns OK or an error.
func write(text: String) -> Error:
	var err: Error = DirAccess.make_dir_recursive_absolute(dir_path)
	if err != OK:
		return err
	var tmp: String = _path(TMP_FILE)
	err = _write_file(tmp, text)
	if err != OK:
		return err
	var check := JSON.new()
	if FileAccess.get_file_as_string(tmp) != text or check.parse(text) != OK:
		return ERR_FILE_CORRUPT
	for i: int in range(BACKUP_COUNT, 1, -1):
		_replace(_path("save.bak%d" % (i - 1)), _path("save.bak%d" % i))
	_replace(_path(SAVE_FILE), _path("save.bak1"))
	return _replace(tmp, _path(SAVE_FILE))


## Candidate files in recovery order: [{"name", "text"}] for those that exist.
func candidates() -> Array[Dictionary]:
	var names: PackedStringArray = [SAVE_FILE, TMP_FILE]
	for i: int in range(1, BACKUP_COUNT + 1):
		names.append("save.bak%d" % i)
	var result: Array[Dictionary] = []
	for file_name: String in names:
		var path: String = _path(file_name)
		if FileAccess.file_exists(path):
			result.append({"name": file_name, "text": FileAccess.get_file_as_string(path)})
	return result


## True when any save or backup file exists.
func has_any_save() -> bool:
	return not candidates().is_empty()


## Decodes candidates in order with `decoder` (text -> result with "ok"). Returns the first
## successful result plus "source"; otherwise {"ok": false, "failures": [...]}.
func load_first_valid(decoder: Callable) -> Dictionary:
	var failures: Array[Dictionary] = []
	for candidate: Dictionary in candidates():
		var result: Dictionary = decoder.call(str(candidate["text"]))
		if bool(result.get("ok", false)):
			result["source"] = candidate["name"]
			result["failures"] = failures
			return result
		(
			failures
			. append(
				{
					"file": candidate["name"],
					"error": result.get("error", ""),
					"message": result.get("message", ""),
				}
			)
		)
	return {"ok": false, "failures": failures, "source": ""}


## Copies the current save aside before an import overwrites it. Returns OK when there was
## nothing to copy.
func backup_before_import() -> Error:
	var source: String = _path(SAVE_FILE)
	if not FileAccess.file_exists(source):
		return OK
	return _write_file(_path(PRE_IMPORT_FILE), FileAccess.get_file_as_string(source))


## Writes the export string to a file next to the saves (visible in the iOS Files app).
func write_export(text: String) -> Error:
	var err: Error = DirAccess.make_dir_recursive_absolute(dir_path)
	if err != OK:
		return err
	return _write_file(_path(EXPORT_FILE), text + "\n")


## Absolute-or-user:// path of a file in the save directory.
func path_of(file_name: String) -> String:
	return _path(file_name)


func _path(file_name: String) -> String:
	return dir_path.path_join(file_name)


func _replace(from_path: String, to_path: String) -> Error:
	if not FileAccess.file_exists(from_path):
		return OK
	if FileAccess.file_exists(to_path):
		var removed: Error = DirAccess.remove_absolute(to_path)
		if removed != OK:
			return removed
	return DirAccess.rename_absolute(from_path, to_path)


static func _write_file(path: String, text: String) -> Error:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	var err: Error = file.get_error()
	file.close()
	return err
