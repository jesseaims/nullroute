class_name SaveCodec
extends RefCounted
## Save document <-> GameState, checksums, and the portable export string.
##
## Document: {"schema_version", "app_version", "saved_at_unix", "playtime_s", "state",
## "checksum"}. The checksum is the SHA-256 of the canonical state JSON, computed on the state
## as parsed back from text: sorted keys, every number rounded to CANONICAL_DIGITS significant
## digits (JSON has no integer type, and float parsers may differ in the last bit across
## platforms). It detects corruption and accidental edits; it is not anti-cheat.
## Export string: "NR1:<base64(gzip(document JSON))>:<crc32 of the gzip bytes, 8 hex digits>".

const EXPORT_PREFIX: String = "NR1"
const CANONICAL_DIGITS: int = 12
const ERR_PARSE: String = "parse"
const ERR_NOT_A_SAVE: String = "not_a_save"
const ERR_NEWER_SCHEMA: String = "newer_schema"
const ERR_CHECKSUM: String = "checksum"
const ERR_MIGRATION: String = "migration"
const ERR_FORMAT: String = "bad_format"
const ERR_CRC: String = "crc"
## Theme id that pre-Phase-5 saves list as owned; it means the default theme.
const LEGACY_DEFAULT_THEME: String = "default"

static var _crc_table: PackedInt64Array = PackedInt64Array()


## Builds a save document for `state`.
static func encode(state: GameState, app_version: String, saved_at_unix: int) -> Dictionary:
	var state_dict: Dictionary = state_to_dict(state)
	# Hash the state as it will read back from text, so the check never depends on the
	# platform's float printing/parsing round-tripping bit for bit.
	var reread := JSON.new()
	reread.parse(JSON.stringify(state_dict, "", true, true))
	return {
		"schema_version": Migrations.CURRENT_VERSION,
		"app_version": app_version,
		"saved_at_unix": saved_at_unix,
		"playtime_s": state.playtime_s,
		"state": state_dict,
		"checksum": checksum(reread.data as Dictionary),
	}


## Serializes a document as indented, human-diffable JSON.
static func to_text(doc: Dictionary) -> String:
	return JSON.stringify(doc, "  ", true, true)


## Parses, verifies, migrates and decodes a save. Returns
## {"ok", "error", "message", "state", "doc", "migrated_from"}.
static func decode_text(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		return _fail(ERR_PARSE, "line %d: %s" % [json.get_error_line(), json.get_error_message()])
	if Migrations.is_legacy_skeleton(json.data):
		var legacy_state: Dictionary = Migrations.legacy_skeleton_state(json.data as Dictionary)
		var legacy_doc: Dictionary = {
			"schema_version": Migrations.CURRENT_VERSION,
			"app_version": "0.0.0",
			"saved_at_unix": 0,
			"playtime_s": 0.0,
			"state": legacy_state,
			"checksum": checksum(legacy_state),
		}
		return _decoded(legacy_doc, 0)
	if typeof(json.data) != TYPE_DICTIONARY:
		return _fail(ERR_NOT_A_SAVE, "top level is not an object")
	var doc: Dictionary = json.data
	if not doc.has("state") or typeof(doc["state"]) != TYPE_DICTIONARY:
		return _fail(ERR_NOT_A_SAVE, "missing 'state'")
	var version: int = int(doc.get("schema_version", 0))
	if version > Migrations.CURRENT_VERSION:
		return _fail(
			ERR_NEWER_SCHEMA,
			"saved by a newer version (schema %d > %d)" % [version, Migrations.CURRENT_VERSION]
		)
	if str(doc.get("checksum", "")) != checksum(doc["state"] as Dictionary):
		return _fail(ERR_CHECKSUM, "checksum mismatch")
	var migrated: Dictionary = Migrations.migrate(doc)
	if not bool(migrated["ok"]):
		return _fail(ERR_MIGRATION, str(migrated["error"]))
	return _decoded(migrated["doc"] as Dictionary, version)


## SHA-256 of the canonical JSON of `state_dict`.
static func checksum(state_dict: Dictionary) -> String:
	return canonical_json(state_dict).sha256_text()


## Deterministic JSON: sorted keys, every number as a float rounded to CANONICAL_DIGITS
## significant digits (absorbs last-bit differences between platforms' float parsers).
static func canonical_json(value: Variant) -> String:
	return JSON.stringify(_numbers_as_float(value), "", true, false)


## Wraps a document into the portable export string.
static func export_string(doc: Dictionary) -> String:
	var compressed: PackedByteArray = to_text(doc).to_utf8_buffer().compress(
		FileAccess.COMPRESSION_GZIP
	)
	return "%s:%s:%s" % [EXPORT_PREFIX, Marshalls.raw_to_base64(compressed), crc32_hex(compressed)]


## Decodes an export string (whitespace around it is ignored). Same result shape as
## `decode_text`, with extra errors ERR_FORMAT and ERR_CRC.
static func import_string(text: String) -> Dictionary:
	var parts: PackedStringArray = text.strip_edges().split(":")
	if parts.size() != 3 or parts[0] != EXPORT_PREFIX or parts[1].is_empty():
		return _fail(ERR_FORMAT, "not a NULLROUTE export string")
	var compressed: PackedByteArray = Marshalls.base64_to_raw(parts[1])
	if compressed.is_empty():
		return _fail(ERR_FORMAT, "invalid base64")
	if crc32_hex(compressed) != parts[2].to_lower():
		return _fail(ERR_CRC, "export string is damaged (CRC mismatch)")
	var raw: PackedByteArray = compressed.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	if raw.is_empty():
		return _fail(ERR_FORMAT, "cannot decompress")
	return decode_text(raw.get_string_from_utf8())


## Summary shown before an import: lifetime hashes, prestiges, playtime, saved-at date.
static func preview(doc: Dictionary) -> Dictionary:
	var state: GameState = state_from_dict(doc.get("state", {}) as Dictionary)
	return {
		"lifetime_hashes": state.lifetime_hashes,
		"prestiges": state.prestiges,
		"playtime_s": state.playtime_s,
		"saved_at_unix": int(doc.get("saved_at_unix", 0)),
		"app_version": str(doc.get("app_version", "")),
	}


## CRC-32 (IEEE 802.3) of `bytes`, as 8 lowercase hex digits.
static func crc32_hex(bytes: PackedByteArray) -> String:
	if _crc_table.is_empty():
		_crc_table.resize(256)
		for n: int in 256:
			var c: int = n
			for k: int in 8:
				c = (0xEDB88320 ^ (c >> 1)) if (c & 1) != 0 else (c >> 1)
			_crc_table[n] = c
	var crc: int = 0xFFFFFFFF
	for byte: int in bytes:
		crc = _crc_table[(crc ^ byte) & 0xFF] ^ (crc >> 8)
	return "%08x" % (crc ^ 0xFFFFFFFF)


## GameState -> schema-1 dictionary.
static func state_to_dict(state: GameState) -> Dictionary:
	var gens: Dictionary = {}
	for rig_id: String in state.generators:
		gens[rig_id] = {"owned": state.generators[rig_id]}
	var buffs: Array = []
	for buff: Buff in state.buffs:
		buffs.append(
			{
				"id": buff.id,
				"kind": buff.kind,
				"factor": buff.factor,
				"remaining_s": buff.remaining_s
			}
		)
	return {
		"currencies":
		{
			"hashes": state.hashes.to_dict(),
			"credits": state.credits,
			"zero_days": state.zero_days,
			"kernel_fragments": state.kernel_fragments,
		},
		"singularity": {"zd_earned_cycle": state.zd_earned_cycle},
		"run":
		{
			"hashes_total": state.run_hashes.to_dict(),
			"taps": state.run_taps,
			"started_at_unix": state.run_started_at_unix,
		},
		"generators": gens,
		"revealed_generators": state.revealed_generators.keys(),
		"upgrades": state.upgrades.keys(),
		"exploits": state.exploits.keys(),
		"kernel_modules": state.kernel_modules.keys(),
		"achievements": {"unlocked": state.achievements.keys(), "progress": {}},
		"operations": {"slots": _slots_to_array(state.operations)},
		"buffs": buffs,
		"overclock":
		{
			"meter": state.overclock_meter,
			"cooldown_remaining_s": state.overclock_cooldown_s,
			"seconds_since_tap": state.seconds_since_tap,
		},
		"events":
		{
			"seen": state.events_seen,
			"caught": state.events_caught,
			"next_in_s": state.events_next_in_s,
		},
		"stats":
		{
			"lifetime_hashes": state.lifetime_hashes.to_dict(),
			"taps_total": state.taps_total,
			"operations_done": state.operations_done,
			"prestiges": state.prestiges,
			"singularities": state.singularities,
			"playtime_s": state.playtime_s,
			"offline_hours_max": state.offline_hours_max,
		},
		"flags": state.flags.duplicate(true),
		"black_market":
		{
			"themes": state.themes_owned.keys(),
			"items": state.market_items.duplicate(),
			"active_theme": state.active_theme,
			"fragments": state.theme_fragments,
			"season_tokens": state.season_tokens.duplicate(),
		},
		"prestige_layers": state.prestige_layers.duplicate(true),
	}


## Schema-1 dictionary -> GameState. Missing or malformed fields fall back to defaults.
static func state_from_dict(data: Dictionary) -> GameState:
	var state := GameState.new()
	var currencies: Dictionary = _dict(data, "currencies")
	state.hashes = _big(currencies, "hashes")
	state.credits = _int(currencies, "credits")
	state.zero_days = _int(currencies, "zero_days")
	state.kernel_fragments = _int(currencies, "kernel_fragments")
	# Saves from before prestige layer 2 have no block: -1 asks Singularity.backfill_cycle.
	var singularity: Dictionary = _dict(data, "singularity")
	state.zd_earned_cycle = (
		_int(singularity, "zd_earned_cycle") if singularity.has("zd_earned_cycle") else -1
	)
	var run: Dictionary = _dict(data, "run")
	state.run_hashes = _big(run, "hashes_total")
	state.run_taps = _int(run, "taps")
	state.run_started_at_unix = _int(run, "started_at_unix")
	var gens: Dictionary = _dict(data, "generators")
	for rig_id: Variant in gens:
		var entry: Variant = gens[rig_id]
		if typeof(entry) == TYPE_DICTIONARY:
			var owned: int = _int(entry as Dictionary, "owned")
			if owned > 0:
				state.generators[str(rig_id)] = owned
	for rig_id: String in _strings(data.get("revealed_generators")):
		state.revealed_generators[rig_id] = true
	for upgrade_id: String in _strings(data.get("upgrades")):
		state.upgrades[upgrade_id] = true
	for exploit_id: String in _strings(data.get("exploits")):
		state.exploits[exploit_id] = true
	for module_id: String in _strings(data.get("kernel_modules")):
		state.kernel_modules[module_id] = true
	for badge_id: String in _strings(_dict(data, "achievements").get("unlocked")):
		state.achievements[badge_id] = true
	var raw_buffs: Variant = data.get("buffs", [])
	if typeof(raw_buffs) == TYPE_ARRAY:
		for raw: Variant in raw_buffs as Array:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var b: Dictionary = raw
			var remaining: float = _float(b, "remaining_s")
			if remaining > 0.0:
				state.buffs.append(
					Buff.new(
						str(b.get("id", "")),
						str(b.get("kind", Buff.KIND_PRODUCTION)),
						_float(b, "factor", 1.0),
						remaining
					)
				)
	var overclock: Dictionary = _dict(data, "overclock")
	state.overclock_meter = _float(overclock, "meter")
	state.overclock_cooldown_s = _float(overclock, "cooldown_remaining_s")
	state.seconds_since_tap = _float(overclock, "seconds_since_tap")
	var events: Dictionary = _dict(data, "events")
	state.events_seen = _int(events, "seen")
	state.events_caught = _int(events, "caught")
	state.events_next_in_s = _float(events, "next_in_s", -1.0)
	var stats: Dictionary = _dict(data, "stats")
	state.lifetime_hashes = _big(stats, "lifetime_hashes")
	state.taps_total = _int(stats, "taps_total")
	state.operations_done = _int(stats, "operations_done")
	state.prestiges = _int(stats, "prestiges")
	state.singularities = _int(stats, "singularities")
	state.playtime_s = _float(stats, "playtime_s")
	state.offline_hours_max = _float(stats, "offline_hours_max")
	state.flags = _dict(data, "flags").duplicate(true)
	var layers: Variant = data.get("prestige_layers")
	if typeof(layers) == TYPE_ARRAY and not (layers as Array).is_empty():
		state.prestige_layers.clear()
		for layer: Variant in layers as Array:
			if typeof(layer) == TYPE_DICTIONARY:
				state.prestige_layers.append((layer as Dictionary).duplicate(true))
	state.operations = _slots_from(_dict(data, "operations").get("slots"))
	_read_market(state, _dict(data, "black_market"))
	return state


static func _slots_to_array(slots: Array[Dictionary]) -> Array:
	var out: Array = []
	for slot: Dictionary in slots:
		out.append(slot.duplicate(true))
	return out


static func _slots_from(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item: Variant in raw as Array:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = item
		var target: String = str(d.get("target", ""))
		if target.is_empty():
			continue
		var slot: Dictionary = {
			"target": target,
			"tier": _int(d, "tier"),
			"started_at_unix": _int(d, "started_at_unix"),
			"ends_at_unix": _int(d, "ends_at_unix"),
			"announced": d.get("announced", false) == true,
		}
		out.append(slot)
	return out


## Black Market block. Schema-1 saves written before Phase 5 hold
## {"themes": ["default"], "items": []}: "default" is the always-owned default theme.
static func _read_market(state: GameState, market: Dictionary) -> void:
	for theme_id: String in _strings(market.get("themes")):
		if theme_id != LEGACY_DEFAULT_THEME:
			state.themes_owned[theme_id] = true
	var items: Variant = market.get("items")
	if typeof(items) == TYPE_DICTIONARY:
		for item_id: Variant in items as Dictionary:
			var count: int = _int(items as Dictionary, item_id)
			if count > 0 and not str(item_id).is_empty():
				state.market_items[str(item_id)] = count
	elif typeof(items) == TYPE_ARRAY:
		for item_id: String in _strings(items):
			state.market_items[item_id] = 1
	var active: Variant = market.get("active_theme", "")
	state.active_theme = str(active) if typeof(active) == TYPE_STRING else ""
	if state.active_theme == LEGACY_DEFAULT_THEME:
		state.active_theme = ""
	state.theme_fragments = _int(market, "fragments")
	var tokens: Variant = market.get("season_tokens")
	if typeof(tokens) == TYPE_DICTIONARY:
		for season_id: Variant in tokens as Dictionary:
			var count: int = _int(tokens as Dictionary, season_id)
			if count > 0 and not str(season_id).is_empty():
				state.season_tokens[str(season_id)] = count


static func _decoded(doc: Dictionary, migrated_from: int) -> Dictionary:
	return {
		"ok": true,
		"error": "",
		"message": "",
		"state": state_from_dict(doc["state"] as Dictionary),
		"doc": doc,
		"migrated_from": migrated_from,
	}


static func _fail(code: String, message: String) -> Dictionary:
	return {
		"ok": false,
		"error": code,
		"message": message,
		"state": null,
		"doc": {},
		"migrated_from": -1
	}


static func _numbers_as_float(value: Variant) -> Variant:
	match typeof(value):
		TYPE_INT:
			return _quantize(float(value))
		TYPE_FLOAT:
			return _quantize(value as float)
		TYPE_DICTIONARY:
			var out: Dictionary = {}
			var dict: Dictionary = value
			for key: Variant in dict:
				out[str(key)] = _numbers_as_float(dict[key])
			return out
		TYPE_ARRAY:
			var out_array: Array = []
			for item: Variant in value as Array:
				out_array.append(_numbers_as_float(item))
			return out_array
		TYPE_PACKED_STRING_ARRAY:
			return Array(value as PackedStringArray)
	return value


static func _quantize(x: float) -> String:
	if is_zero_approx(x) or not is_finite(x):
		return str(x) if not is_zero_approx(x) else "0"
	var exponent: int = floori(log(absf(x)) / log(10.0))
	var mantissa: float = x / pow(10.0, exponent)
	if absf(mantissa) >= 10.0:
		mantissa /= 10.0
		exponent += 1
	elif absf(mantissa) < 1.0:
		mantissa *= 10.0
		exponent -= 1
	return "%se%d" % [String.num(mantissa, CANONICAL_DIGITS - 1), exponent]


static func _dict(data: Dictionary, key: String) -> Dictionary:
	var value: Variant = data.get(key)
	return value if typeof(value) == TYPE_DICTIONARY else {}


static func _int(data: Dictionary, key: String) -> int:
	var value: Variant = data.get(key)
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		return maxi(int(value), 0)
	return 0


static func _float(data: Dictionary, key: String, fallback: float = 0.0) -> float:
	var value: Variant = data.get(key)
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		var number: float = float(value)
		return number if is_finite(number) else fallback
	return fallback


static func _big(data: Dictionary, key: String) -> BigNum:
	var value: Variant = data.get(key)
	return (
		BigNum.from_dict(value as Dictionary) if typeof(value) == TYPE_DICTIONARY else BigNum.zero()
	)


static func _strings(value: Variant) -> PackedStringArray:
	var out: PackedStringArray = []
	if typeof(value) == TYPE_ARRAY:
		for item: Variant in value as Array:
			if typeof(item) == TYPE_STRING and not str(item).is_empty():
				out.append(str(item))
	return out
