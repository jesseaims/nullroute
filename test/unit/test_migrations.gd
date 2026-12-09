extends GutTest

const LEGACY_FIXTURE: String = "res://test/fixtures/save_legacy_skeleton.json"


func test_current_version_needs_no_steps() -> void:
	var result: Dictionary = Migrations.migrate({"schema_version": Migrations.CURRENT_VERSION})
	assert_true(result["ok"])


func test_chain_runs_every_step_in_order() -> void:
	var chain: Dictionary[int, Callable] = {
		1:
		func(doc: Dictionary) -> Dictionary:
			doc["trail"] = "1"
			return doc,
		2:
		func(doc: Dictionary) -> Dictionary:
			doc["trail"] = str(doc["trail"]) + "2"
			return doc,
	}
	var result: Dictionary = Migrations.migrate({"schema_version": 1}, 3, chain)
	assert_true(result["ok"])
	var doc: Dictionary = result["doc"]
	assert_eq(doc["trail"], "12")
	assert_eq(doc["schema_version"], 3)
	assert_eq(result["from"], 1)


func test_missing_step_fails() -> void:
	var chain: Dictionary[int, Callable] = {}
	var result: Dictionary = Migrations.migrate({"schema_version": 1}, 2, chain)
	assert_false(result["ok"])
	assert_string_contains(str(result["error"]), "no migration from schema 1")


func test_newer_and_invalid_versions_fail() -> void:
	assert_false(Migrations.migrate({"schema_version": 99})["ok"])
	assert_false(Migrations.migrate({"schema_version": 0})["ok"])
	assert_false(Migrations.migrate({})["ok"])


func test_migration_does_not_mutate_input() -> void:
	var chain: Dictionary[int, Callable] = {
		1:
		func(doc: Dictionary) -> Dictionary:
			doc["x"] = 1
			return doc
	}
	var original: Dictionary = {"schema_version": 1}
	Migrations.migrate(original, 2, chain)
	assert_false(original.has("x"))


func test_legacy_skeleton_save_migrates() -> void:
	var text: String = FileAccess.get_file_as_string(LEGACY_FIXTURE)
	var result: Dictionary = SaveCodec.decode_text(text)
	assert_true(result["ok"], str(result["message"]))
	var state: GameState = result["state"]
	assert_almost_eq(state.hashes.to_float(), 57.0, 1e-9)
	assert_almost_eq(state.lifetime_hashes.to_float(), 57.0, 1e-9)
	assert_eq(state.taps_total, 57)
	assert_eq(result["migrated_from"], 0)


func test_legacy_detection() -> void:
	assert_true(Migrations.is_legacy_skeleton({"schema_version": 1, "taps": 3}))
	assert_false(Migrations.is_legacy_skeleton({"schema_version": 1, "state": {}, "taps": 3}))
	assert_false(Migrations.is_legacy_skeleton([1]))
	var negative: Dictionary = Migrations.legacy_skeleton_state({"taps": -4})
	assert_eq(int((negative["stats"] as Dictionary)["taps_total"]), 0)
