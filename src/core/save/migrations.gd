class_name Migrations
extends RefCounted
## Save-format migrations. Each schema change adds `_vN_to_vN+1` to `steps()` plus a test with a
## fixture of the old format (test/fixtures/save_vN.json). Formats written here are frozen
## copies of old schemas: never build them from today's GameState code.

## Current save schema version.
const CURRENT_VERSION: int = 1
## The Phase 0 walking skeleton stored {"schema_version": 1, "taps": N} in this file.
const LEGACY_SKELETON_FILE: String = "skeleton_save.json"


## Migration chain: version -> callable(doc: Dictionary) -> Dictionary at version + 1.
static func steps() -> Dictionary[int, Callable]:
	return {}


## Migrates `doc` up to `target`. Returns {"ok", "doc", "from", "error"}.
static func migrate(
	doc: Dictionary, target: int = CURRENT_VERSION, chain: Dictionary[int, Callable] = steps()
) -> Dictionary:
	var version: int = int(doc.get("schema_version", 0))
	var result: Dictionary = {"ok": false, "doc": doc, "from": version, "error": ""}
	if version < 1:
		result["error"] = "unknown schema version %d" % version
		return result
	if version > target:
		result["error"] = "save is from a newer version (schema %d > %d)" % [version, target]
		return result
	var current: Dictionary = doc
	while version < target:
		if not chain.has(version):
			result["error"] = "no migration from schema %d" % version
			return result
		var step: Callable = chain[version]
		current = step.call(current.duplicate(true))
		version += 1
		current["schema_version"] = version
	result["ok"] = true
	result["doc"] = current
	return result


## True for the Phase 0 skeleton save ({"schema_version": 1, "taps": N}, no "state").
static func is_legacy_skeleton(data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var dict: Dictionary = data
	return dict.has("taps") and not dict.has("state")


## Converts the skeleton save to a schema-1 state dictionary: every tap had given 1 hash.
static func legacy_skeleton_state(data: Dictionary) -> Dictionary:
	var raw_taps: Variant = data.get("taps", 0)
	var taps: int = 0
	if typeof(raw_taps) == TYPE_INT or typeof(raw_taps) == TYPE_FLOAT:
		taps = maxi(int(raw_taps), 0)
	var hashes: Dictionary = BigNum.from_float(taps).to_dict()
	return {
		"currencies": {"hashes": hashes, "credits": 0, "zero_days": 0, "kernel_fragments": 0},
		"run": {"hashes_total": hashes.duplicate(), "taps": taps, "started_at_unix": 0},
		"stats": {"lifetime_hashes": hashes.duplicate(), "taps_total": taps},
	}
