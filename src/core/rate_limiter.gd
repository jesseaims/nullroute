class_name RateLimiter
extends RefCounted
## Lets an action through at most `max_per_s` times per second (sound and haptic throttling).
## Time is passed in, so it works with any clock.

var min_interval_s: float = 0.0

var _has_last: bool = false
var _last_s: float = 0.0


func _init(max_per_s: float = 10.0) -> void:
	min_interval_s = 1.0 / maxf(max_per_s, 0.001)


## True (and records the time) when the action may run at `now_s`.
func allow(now_s: float) -> bool:
	if _has_last and now_s - _last_s < min_interval_s:
		return false
	_has_last = true
	_last_s = now_s
	return true


## Forgets the last allowed time.
func reset() -> void:
	_has_last = false
