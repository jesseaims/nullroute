class_name FixedStep
extends RefCounted
## Fixed-timestep accumulator: converts frame deltas into a whole number of logic steps.
## Frame time beyond `max_catch_up_s` is dropped (long gaps go through the offline path).

var step_s: float = 0.1
var max_catch_up_s: float = 1.0
var _accumulator: float = 0.0


func _init(step: float = 0.1, max_catch_up: float = 1.0) -> void:
	step_s = step
	max_catch_up_s = max_catch_up


## Adds a frame delta and returns how many steps to simulate now.
func advance(delta: float) -> int:
	if delta <= 0.0 or step_s <= 0.0:
		return 0
	_accumulator += minf(delta, max_catch_up_s)
	var steps: int = floori(_accumulator / step_s + 1e-9)
	_accumulator = maxf(_accumulator - steps * step_s, 0.0)
	return steps


## Clears pending time (after a pause or a state replacement).
func reset() -> void:
	_accumulator = 0.0
