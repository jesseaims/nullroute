class_name Buff
extends RefCounted
## A temporary multiplier (overclock, frenzies). Ticks only while the app is active.

const KIND_PRODUCTION: String = "production"
const KIND_TAP: String = "tap"

var id: String = ""
var kind: String = KIND_PRODUCTION
var factor: float = 1.0
var remaining_s: float = 0.0


func _init(
	buff_id: String = "", buff_kind: String = KIND_PRODUCTION, f: float = 1.0, s: float = 0.0
) -> void:
	id = buff_id
	kind = buff_kind
	factor = f
	remaining_s = s
