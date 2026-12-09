class_name DataValidator
extends SceneTree
## Validates game content and translations.
##
## Usage: godot --headless -s tools/validate_data.gd
## Exit code 0 when everything is valid, 1 otherwise. Checks:
## - every data/*.json parses; ContentDB schema, unique ids, references, numeric sanity,
##   increasing rig costs and production;
## - i18n/strings.csv: header "keys,en,it", unique keys, both languages filled, every key used by
##   content or code exists, and no key is left unused.
## Code keys are string literals in src/ (.gd, .tscn) shaped like KEYS (UPPER_SNAKE with at least
## one underscore); `tr("...")` literals must exist. Never build keys dynamically: list them.

const DATA_DIR: String = "res://data"
const STRINGS_PATH: String = "res://i18n/strings.csv"
const SOURCE_DIR: String = "res://src"
const SOURCE_EXTENSIONS: Array[String] = ["gd", "tscn"]
const LANGUAGES: Array[String] = ["en", "it"]
## Keys with these prefixes belong to content and must be referenced by it.
const CONTENT_KEY_PREFIXES: Array[String] = ["GEN_", "UPG_"]


func _init() -> void:
	var errors: PackedStringArray = validate_project(DATA_DIR, STRINGS_PATH)
	for message: String in errors:
		printerr("validate_data: %s" % message)
	if errors.is_empty():
		print("validate_data: OK")
		quit(0)
	else:
		printerr("validate_data: %d error(s)" % errors.size())
		quit(1)


## Runs every check and returns one message per problem.
static func validate_project(data_dir: String, strings_path: String) -> PackedStringArray:
	var errors: PackedStringArray = validate_dir(data_dir)
	if not errors.is_empty():
		return errors
	var db: ContentDB = ContentDB.load_from_dir(data_dir)
	errors.append_array(db.errors)
	var strings: Dictionary = {}
	errors.append_array(read_strings(strings_path, strings))
	var used: PackedStringArray = db.string_keys()
	used.append_array(code_keys(SOURCE_DIR, strings, errors))
	errors.append_array(check_keys(used, strings, true))
	return errors


## Translation keys referenced by source files under `dir`: every KEY-shaped string literal that
## exists in `strings`. A `tr("...")` literal missing from `strings` is reported in `errors`.
static func code_keys(
	dir: String, strings: Dictionary, errors: PackedStringArray
) -> PackedStringArray:
	var keys: PackedStringArray = []
	var literal := RegEx.create_from_string('"([A-Z][A-Z0-9]*(?:_[A-Z0-9]+)+)"')
	var tr_call := RegEx.create_from_string('\\btr\\("([^"]+)"\\)')
	for path: String in _source_files(dir):
		var text: String = FileAccess.get_file_as_string(path)
		for found: RegExMatch in literal.search_all(text):
			if strings.has(found.get_string(1)):
				keys.append(found.get_string(1))
		for found: RegExMatch in tr_call.search_all(text):
			if not strings.has(found.get_string(1)):
				errors.append(
					"%s: tr() key '%s' is not in strings.csv" % [path, found.get_string(1)]
				)
	return keys


static func _source_files(dir: String) -> PackedStringArray:
	var files: PackedStringArray = []
	if not DirAccess.dir_exists_absolute(dir):
		return files
	for sub: String in DirAccess.get_directories_at(dir):
		files.append_array(_source_files(dir.path_join(sub)))
	for file_name: String in DirAccess.get_files_at(dir):
		if SOURCE_EXTENSIONS.has(file_name.get_extension()):
			files.append(dir.path_join(file_name))
	return files


## Checks that every JSON file in `dir_path` parses.
static func validate_dir(dir_path: String) -> PackedStringArray:
	var errors: PackedStringArray = []
	if not DirAccess.dir_exists_absolute(dir_path):
		return errors
	for file_name: String in DirAccess.get_files_at(dir_path):
		if file_name.get_extension() != "json":
			continue
		var path: String = dir_path.path_join(file_name)
		var json := JSON.new()
		var err: Error = json.parse(FileAccess.get_file_as_string(path))
		if err != OK:
			errors.append("%s:%d: %s" % [path, json.get_error_line(), json.get_error_message()])
	return errors


## Reads the translation CSV into `out` (key -> {lang: text}); returns problems found.
static func read_strings(path: String, out: Dictionary) -> PackedStringArray:
	var errors: PackedStringArray = []
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		errors.append("%s: cannot open" % path)
		return errors
	var header: PackedStringArray = file.get_csv_line()
	var expected: PackedStringArray = PackedStringArray(["keys"] + LANGUAGES)
	if header != expected:
		errors.append("%s: header must be '%s'" % [path, ",".join(expected)])
		return errors
	var line_number: int = 1
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		line_number += 1
		if row.size() == 1 and row[0].is_empty():
			continue
		if row.size() != expected.size():
			errors.append("%s:%d: expected %d columns" % [path, line_number, expected.size()])
			continue
		var key: String = row[0]
		if out.has(key):
			errors.append("%s:%d: duplicate key '%s'" % [path, line_number, key])
			continue
		var texts: Dictionary = {}
		for i: int in LANGUAGES.size():
			var text: String = row[i + 1]
			if text.strip_edges().is_empty():
				errors.append("%s:%d: '%s' has no %s text" % [path, line_number, key, LANGUAGES[i]])
			texts[LANGUAGES[i]] = text
		out[key] = texts
	return errors


## Cross-checks used keys against the translation table. Unused keys are errors: all of them
## when `all_must_be_used`, otherwise only content-prefixed ones.
static func check_keys(
	used_keys: PackedStringArray, strings: Dictionary, all_must_be_used: bool = false
) -> PackedStringArray:
	var errors: PackedStringArray = []
	var used: Dictionary = {}
	for key: String in used_keys:
		used[key] = true
		if not strings.has(key):
			errors.append("strings.csv: missing key '%s'" % key)
	for key: Variant in strings:
		var text_key: String = str(key)
		if all_must_be_used and not used.has(text_key):
			errors.append("strings.csv: unused key '%s'" % text_key)
			continue
		for prefix: String in CONTENT_KEY_PREFIXES:
			if text_key.begins_with(prefix) and not used.has(text_key):
				errors.append("strings.csv: unused key '%s'" % text_key)
				break
	return errors
