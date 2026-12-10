extends GutTest

const FIXTURE_V1: String = "res://test/fixtures/save_v1.json"


func _rich_state() -> GameState:
	var s := GameState.new()
	s.hashes = BigNum.from_string("1.2345678901234567e300")
	s.credits = 12
	s.zero_days = 3
	s.kernel_fragments = 1
	s.run_hashes = BigNum.from_string("4.5e301")
	s.run_taps = 99
	s.run_started_at_unix = 1765000000
	s.generators = {"burner_laptop": 25, "gpu_rig": 3}
	s.revealed_generators = {"burner_laptop": true, "gpu_rig": true}
	s.upgrades = {"tap_01": true}
	s.exploits = {"bf_01": true}
	s.kernel_modules = {"k_01": true}
	s.zd_earned_cycle = 41
	s.singularities = 2
	s.achievements = {"rigs_10_burner": true}
	s.buffs.append(Buff.new("frenzy", Buff.KIND_TAP, 20.0, 7.25))
	s.overclock_meter = 33.3
	s.overclock_cooldown_s = 12.0
	s.seconds_since_tap = 0.4
	s.events_seen = 5
	s.events_caught = 4
	s.events_next_in_s = 100.5
	s.lifetime_hashes = BigNum.from_string("7e305")
	s.taps_total = 1000
	s.operations_done = 2
	s.prestiges = 3
	s.playtime_s = 12345.678
	s.offline_hours_max = 30.0
	s.flags = {"tutorial_done": true, "tabs_unlocked": ["terminal", "rigs"]}
	s.prestige_layers = [{"id": "zero_day", "count": 3}]
	return s


func _assert_same(a: GameState, b: GameState) -> void:
	assert_true(a.hashes.eq(b.hashes), "hashes")
	assert_true(a.run_hashes.eq(b.run_hashes), "run_hashes")
	assert_true(a.lifetime_hashes.eq(b.lifetime_hashes), "lifetime")
	assert_eq(a.credits, b.credits)
	assert_eq(a.zero_days, b.zero_days)
	assert_eq(a.kernel_fragments, b.kernel_fragments)
	assert_eq(a.run_taps, b.run_taps)
	assert_eq(a.run_started_at_unix, b.run_started_at_unix)
	assert_eq(a.generators, b.generators)
	assert_eq(a.revealed_generators, b.revealed_generators)
	assert_eq(a.upgrades, b.upgrades)
	assert_eq(a.exploits, b.exploits)
	assert_eq(a.kernel_modules, b.kernel_modules)
	assert_eq(a.zd_earned_cycle, b.zd_earned_cycle)
	assert_eq(a.singularities, b.singularities)
	assert_eq(a.achievements, b.achievements)
	assert_eq(a.buffs.size(), b.buffs.size())
	for i: int in a.buffs.size():
		assert_eq(a.buffs[i].id, b.buffs[i].id)
		assert_eq(a.buffs[i].kind, b.buffs[i].kind)
		assert_almost_eq(a.buffs[i].factor, b.buffs[i].factor, 1e-12)
		assert_almost_eq(a.buffs[i].remaining_s, b.buffs[i].remaining_s, 1e-12)
	assert_almost_eq(a.overclock_meter, b.overclock_meter, 1e-12)
	assert_almost_eq(a.overclock_cooldown_s, b.overclock_cooldown_s, 1e-12)
	assert_almost_eq(a.seconds_since_tap, b.seconds_since_tap, 1e-12)
	assert_eq(a.events_seen, b.events_seen)
	assert_eq(a.events_caught, b.events_caught)
	assert_almost_eq(a.events_next_in_s, b.events_next_in_s, 1e-12)
	assert_eq(a.taps_total, b.taps_total)
	assert_eq(a.operations_done, b.operations_done)
	assert_eq(a.prestiges, b.prestiges)
	assert_almost_eq(a.playtime_s, b.playtime_s, 1e-9)
	assert_almost_eq(a.offline_hours_max, b.offline_hours_max, 1e-12)
	assert_eq(var_to_str(a.flags), var_to_str(b.flags))
	assert_eq(a.prestige_layers.size(), b.prestige_layers.size())


func test_round_trip_through_text() -> void:
	var original: GameState = _rich_state()
	var text: String = SaveCodec.to_text(SaveCodec.encode(original, "0.1.0", 1765300000))
	var result: Dictionary = SaveCodec.decode_text(text)
	assert_true(result["ok"], str(result["message"]))
	_assert_same(original, result["state"] as GameState)
	assert_eq(int((result["doc"] as Dictionary)["saved_at_unix"]), 1765300000)


func test_round_trip_twice_is_stable() -> void:
	var doc: Dictionary = SaveCodec.encode(_rich_state(), "0.1.0", 1)
	var first: Dictionary = SaveCodec.decode_text(SaveCodec.to_text(doc))
	var again: Dictionary = SaveCodec.encode(first["state"] as GameState, "0.1.0", 1)
	assert_eq(again["checksum"], doc["checksum"])


func test_document_header() -> void:
	var doc: Dictionary = SaveCodec.encode(GameState.new(), "9.9.9", 42)
	assert_eq(doc["schema_version"], Migrations.CURRENT_VERSION)
	assert_eq(doc["app_version"], "9.9.9")
	assert_eq(doc["saved_at_unix"], 42)
	assert_eq(str(doc["checksum"]).length(), 64)


func test_checksum_detects_edits() -> void:
	var doc: Dictionary = SaveCodec.encode(_rich_state(), "0.1.0", 1)
	var text: String = SaveCodec.to_text(doc).replace('"taps_total": 1000', '"taps_total": 9999')
	var result: Dictionary = SaveCodec.decode_text(text)
	assert_false(result["ok"])
	assert_eq(result["error"], SaveCodec.ERR_CHECKSUM)


func test_parse_errors_and_non_saves() -> void:
	assert_eq(SaveCodec.decode_text("{broken")["error"], SaveCodec.ERR_PARSE)
	assert_eq(SaveCodec.decode_text("")["error"], SaveCodec.ERR_PARSE)
	assert_eq(SaveCodec.decode_text("[1,2]")["error"], SaveCodec.ERR_NOT_A_SAVE)
	assert_eq(SaveCodec.decode_text('{"schema_version": 1}')["error"], SaveCodec.ERR_NOT_A_SAVE)


func test_newer_schema_is_refused() -> void:
	var doc: Dictionary = SaveCodec.encode(GameState.new(), "0.1.0", 1)
	doc["schema_version"] = Migrations.CURRENT_VERSION + 1
	var result: Dictionary = SaveCodec.decode_text(SaveCodec.to_text(doc))
	assert_false(result["ok"])
	assert_eq(result["error"], SaveCodec.ERR_NEWER_SCHEMA)


func test_v1_fixture_loads() -> void:
	var result: Dictionary = SaveCodec.decode_text(FileAccess.get_file_as_string(FIXTURE_V1))
	assert_true(result["ok"], str(result["message"]))
	var state: GameState = result["state"]
	assert_almost_eq(state.hashes.mantissa, 1.2345678901234, 1e-12)
	assert_eq(state.hashes.exponent, 20)
	assert_eq(state.owned("burner_laptop"), 55)
	assert_eq(state.credits, 42)
	assert_eq(state.zero_days, 7)
	assert_true(state.upgrades.has("firmware_oc_1"))
	assert_eq(state.buffs.size(), 1)
	assert_almost_eq(state.playtime_s, 5231.4, 1e-9)
	assert_eq(result["migrated_from"], 1)
	assert_eq(state.zd_earned_cycle, -1, "saved before layer 2: backfilled when loaded")
	assert_true(state.kernel_modules.is_empty())


func test_missing_fields_use_defaults() -> void:
	var state: GameState = SaveCodec.state_from_dict({"currencies": {"credits": -5}, "buffs": "x"})
	assert_eq(state.credits, 0)
	assert_true(state.hashes.is_zero())
	assert_true(state.buffs.is_empty())
	assert_eq(state.prestige_layers.size(), 1)


func test_canonical_json_ignores_int_float_and_key_order() -> void:
	var a: String = SaveCodec.canonical_json({"b": 1, "a": [2, {"z": 3}]})
	var b: String = SaveCodec.canonical_json({"a": [2.0, {"z": 3.0}], "b": 1.0})
	assert_eq(a, b)


func test_export_import_round_trip() -> void:
	var original: GameState = _rich_state()
	var exported: String = SaveCodec.export_string(SaveCodec.encode(original, "0.1.0", 1765300000))
	assert_true(exported.begins_with("NR1:"))
	var result: Dictionary = SaveCodec.import_string("  \n" + exported + "\n ")
	assert_true(result["ok"], str(result["message"]))
	_assert_same(original, result["state"] as GameState)


func test_export_is_compact() -> void:
	var doc: Dictionary = SaveCodec.encode(_rich_state(), "0.1.0", 1)
	assert_lt(SaveCodec.export_string(doc).length(), SaveCodec.to_text(doc).length())


func test_import_rejects_bad_strings() -> void:
	assert_eq(SaveCodec.import_string("hello")["error"], SaveCodec.ERR_FORMAT)
	assert_eq(SaveCodec.import_string("NR2:abc:00000000")["error"], SaveCodec.ERR_FORMAT)
	assert_eq(SaveCodec.import_string("NR1::00000000")["error"], SaveCodec.ERR_FORMAT)
	var good: String = SaveCodec.export_string(SaveCodec.encode(GameState.new(), "0.1.0", 1))
	var parts: PackedStringArray = good.split(":")
	var bad_crc: String = "%s:%s:%s" % [parts[0], parts[1], "deadbeef"]
	assert_eq(SaveCodec.import_string(bad_crc)["error"], SaveCodec.ERR_CRC)
	var payload: String = parts[1]
	var flipped: String = payload.substr(0, 10) + ("A" if payload[10] != "A" else "B")
	flipped += payload.substr(11)
	var damaged: Dictionary = SaveCodec.import_string("%s:%s:%s" % [parts[0], flipped, parts[2]])
	assert_false(damaged["ok"])


func test_crc32_known_value() -> void:
	assert_eq(SaveCodec.crc32_hex("123456789".to_ascii_buffer()), "cbf43926")
	assert_eq(SaveCodec.crc32_hex(PackedByteArray()), "00000000")


func test_preview() -> void:
	var doc: Dictionary = SaveCodec.encode(_rich_state(), "0.1.0", 1765300000)
	var preview: Dictionary = SaveCodec.preview(doc)
	assert_true((preview["lifetime_hashes"] as BigNum).eq(BigNum.from_string("7e305")))
	assert_eq(preview["prestiges"], 3)
	assert_almost_eq(float(preview["playtime_s"]), 12345.678, 1e-9)
	assert_eq(preview["saved_at_unix"], 1765300000)


func test_save_size_budget() -> void:
	var doc: Dictionary = SaveCodec.encode(_rich_state(), "0.1.0", 1)
	assert_lt(SaveCodec.to_text(doc).length(), 50 * 1024, "save must stay under 50 KB")


func test_checksum_tolerates_last_bit_float_differences() -> void:
	var state := GameState.new()
	state.playtime_s = 0.1 + 0.2
	var text: String = SaveCodec.to_text(SaveCodec.encode(state, "0.1.0", 1))
	assert_string_contains(text, "0.30000000000000004")
	var nudged: String = text.replace("0.30000000000000004", "0.3000000000000001")
	var result: Dictionary = SaveCodec.decode_text(nudged)
	assert_true(result["ok"], str(result["message"]))


func test_checksum_still_catches_visible_float_edits() -> void:
	var state := GameState.new()
	state.playtime_s = 1234.5
	var text: String = SaveCodec.to_text(SaveCodec.encode(state, "0.1.0", 1))
	var edited: String = text.replace("1234.5", "1234.6")
	assert_eq(SaveCodec.decode_text(edited)["error"], SaveCodec.ERR_CHECKSUM)
