extends GutTest

const DIR: String = "user://gut_save_store"

var _store: SaveStore


func before_each() -> void:
	_wipe()
	_store = SaveStore.new(DIR)


func after_all() -> void:
	_wipe()


func _wipe() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for file_name: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file_name))
	DirAccess.remove_absolute(DIR)


func _save_text(taps: int) -> String:
	var state := GameState.new()
	state.taps_total = taps
	return SaveCodec.to_text(SaveCodec.encode(state, "0.1.0", taps))


func _put(file_name: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var file: FileAccess = FileAccess.open(_store.path_of(file_name), FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _taps_in(file_name: String) -> int:
	var text: String = FileAccess.get_file_as_string(_store.path_of(file_name))
	return (SaveCodec.decode_text(text)["state"] as GameState).taps_total


func _load() -> Dictionary:
	return _store.load_first_valid(SaveCodec.decode_text)


func test_write_creates_save_and_no_tmp() -> void:
	assert_false(_store.has_any_save())
	assert_eq(_store.write(_save_text(1)), OK)
	assert_true(FileAccess.file_exists(_store.path_of(SaveStore.SAVE_FILE)))
	assert_false(FileAccess.file_exists(_store.path_of(SaveStore.TMP_FILE)))
	assert_eq(_taps_in(SaveStore.SAVE_FILE), 1)


func test_rotation_keeps_three_backups() -> void:
	for taps: int in range(1, 7):
		assert_eq(_store.write(_save_text(taps)), OK)
	assert_eq(_taps_in(SaveStore.SAVE_FILE), 6)
	assert_eq(_taps_in("save.bak1"), 5)
	assert_eq(_taps_in("save.bak2"), 4)
	assert_eq(_taps_in("save.bak3"), 3)
	assert_false(FileAccess.file_exists(_store.path_of("save.bak4")))


func test_write_refuses_invalid_json() -> void:
	_store.write(_save_text(1))
	assert_ne(_store.write("{not json"), OK)
	assert_eq(_taps_in(SaveStore.SAVE_FILE), 1, "previous save untouched")


func test_loads_main_save_first() -> void:
	_store.write(_save_text(1))
	_store.write(_save_text(2))
	var result: Dictionary = _load()
	assert_true(result["ok"])
	assert_eq(result["source"], SaveStore.SAVE_FILE)
	assert_eq((result["state"] as GameState).taps_total, 2)


func test_corrupted_save_falls_back_to_backup() -> void:
	_store.write(_save_text(1))
	_store.write(_save_text(2))
	_put(SaveStore.SAVE_FILE, '{"schema_version": 1, "sta')
	var result: Dictionary = _load()
	assert_true(result["ok"])
	assert_eq(result["source"], "save.bak1")
	assert_eq((result["state"] as GameState).taps_total, 1)
	assert_eq((result["failures"] as Array).size(), 1)


func test_tampered_save_falls_back_to_backup() -> void:
	_store.write(_save_text(1))
	_store.write(_save_text(2))
	var text: String = FileAccess.get_file_as_string(_store.path_of(SaveStore.SAVE_FILE))
	_put(SaveStore.SAVE_FILE, text.replace('"taps_total": 2', '"taps_total": 99'))
	assert_eq(_load()["source"], "save.bak1")


func test_crash_before_rename_recovers_from_tmp() -> void:
	# Crash after rotating save.json -> bak1 but before tmp -> save.json.
	_store.write(_save_text(1))
	DirAccess.rename_absolute(_store.path_of(SaveStore.SAVE_FILE), _store.path_of("save.bak1"))
	_put(SaveStore.TMP_FILE, _save_text(2))
	var result: Dictionary = _load()
	assert_eq(result["source"], SaveStore.TMP_FILE)
	assert_eq((result["state"] as GameState).taps_total, 2)


func test_half_written_tmp_is_ignored() -> void:
	_store.write(_save_text(1))
	_put(SaveStore.TMP_FILE, _save_text(2).substr(0, 40))
	var result: Dictionary = _load()
	assert_eq(result["source"], SaveStore.SAVE_FILE)
	assert_eq((result["state"] as GameState).taps_total, 1)
	assert_eq(_store.write(_save_text(3)), OK, "a stale tmp does not block the next write")
	assert_eq(_taps_in(SaveStore.SAVE_FILE), 3)


func test_everything_corrupted_deletes_nothing() -> void:
	_put(SaveStore.SAVE_FILE, "garbage")
	_put("save.bak1", "{}")
	var result: Dictionary = _load()
	assert_false(result["ok"])
	assert_eq((result["failures"] as Array).size(), 2)
	assert_eq(FileAccess.get_file_as_string(_store.path_of(SaveStore.SAVE_FILE)), "garbage")
	assert_true(FileAccess.file_exists(_store.path_of("save.bak1")))


func test_backup_before_import_and_export_file() -> void:
	assert_eq(_store.backup_before_import(), OK, "nothing to back up is fine")
	_store.write(_save_text(4))
	assert_eq(_store.backup_before_import(), OK)
	assert_eq(_taps_in(SaveStore.PRE_IMPORT_FILE), 4)
	assert_eq(_store.write_export("NR1:abc:00000000"), OK)
	var exported: String = FileAccess.get_file_as_string(_store.path_of(SaveStore.EXPORT_FILE))
	assert_eq(exported.strip_edges(), "NR1:abc:00000000")
