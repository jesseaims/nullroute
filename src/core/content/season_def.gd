class_name SeasonDef
extends RefCounted
## A seasonal event, parsed from data/seasons.json (Phase 8.5). It recurs every year between
## two calendar days of the player's local date, both included; the window may wrap past the new
## year (start after end).

var id: String = ""
var name_key: String = ""
var desc_key: String = ""
## Translation key of the season's token name (plural, used as "{count} {name}").
var token_key: String = ""
## First and last day, as [month, day].
var start: Vector2i = Vector2i.ONE
var end: Vector2i = Vector2i.ONE
## Names of the intrusion events while the season runs (replace the usual kinds).
var event_name_keys: Array[String] = []
## Tokens granted per caught intrusion event, both included.
var tokens_min: int = 1
var tokens_max: int = 1


## True when [param month]/[param day] falls inside the window.
func contains(month: int, day: int) -> bool:
	var today := Vector2i(month, day)
	if _before_or_equal(start, end):
		return _before_or_equal(start, today) and _before_or_equal(today, end)
	return _before_or_equal(start, today) or _before_or_equal(today, end)


static func _before_or_equal(a: Vector2i, b: Vector2i) -> bool:
	return a.x < b.x or (a.x == b.x and a.y <= b.y)
