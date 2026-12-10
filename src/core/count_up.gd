class_name CountUp
extends RefCounted
## A displayed number that counts up to big jumps (brief 9.1 juice) instead of snapping.
## Small changes (normal production, spending) show at once; a rise of more than `jump_ratio`
## animates over `duration_s` in log space, so 1e3 -> 1e9 reads as digits rolling up.

var duration_s: float = 0.6
var jump_ratio: float = 1.25
## Off (Reduce Motion): every change shows at once.
var enabled: bool = true

var _shown: BigNum = BigNum.zero()
var _from: BigNum = BigNum.zero()
var _to: BigNum = BigNum.zero()
var _t: float = 1.0


## Sets the real value. Starts a count-up when it jumped, else shows it at once (keeping a
## running count-up aimed at the new value).
func set_target(value: BigNum) -> void:
	if animating():
		_to = value.copy()
		return
	var jumped: bool = enabled and value.gt(_shown.mul_float(jump_ratio)) and not _shown.is_zero()
	if jumped:
		_from = _shown.copy()
		_to = value.copy()
		_t = 0.0
		return
	_shown = value.copy()


## Advances time; returns the value to display.
func advance(delta: float) -> BigNum:
	if not animating():
		return _shown
	_t = minf(_t + delta / maxf(duration_s, 0.001), 1.0)
	_shown = _to.copy() if _t >= 1.0 else lerp_log(_from, _to, ease_out(_t))
	return _shown


## True while counting up.
func animating() -> bool:
	return _t < 1.0


## Value to display now.
func shown() -> BigNum:
	return _shown


## Jumps to `value` with no animation.
func snap(value: BigNum) -> void:
	_shown = value.copy()
	_to = value.copy()
	_t = 1.0


## Interpolates between two positive values in log space (`from` zero counts as 1).
static func lerp_log(from: BigNum, to: BigNum, t: float) -> BigNum:
	if t >= 1.0 or to.is_zero():
		return to.copy()
	var a: float = 0.0 if from.is_zero() else from.log10()
	var value: float = lerpf(a, to.log10(), clampf(t, 0.0, 1.0))
	var e: int = floori(value)
	return BigNum.from_parts(pow(10.0, value - e), e)


## Cubic ease-out: fast start, gentle landing.
static func ease_out(t: float) -> float:
	var inv: float = 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - inv * inv * inv
