class_name BigNum
extends RefCounted
## Non-negative arbitrary-magnitude number: mantissa in [1, 10) times 10^exponent.
##
## Plain floats overflow near 1e308; idle games go far beyond. BigNum is non-negative by design
## (currencies, costs, rates): negative inputs clamp to zero and `sub` saturates at zero.
## Operations return new instances; the `*_in_place` variants mutate for hot paths.

## Exponent gap beyond which the smaller operand cannot affect a float mantissa.
const PRECISION_DIGITS: int = 17
## Exponents within +/- this range use plain float math (fast path).
const FAST_PATH_EXPONENT: int = 290
## Largest finite value `to_float` returns instead of infinity.
const FLOAT_MAX: float = 1.7976931348623157e308

var mantissa: float = 0.0
var exponent: int = 0


## Creates zero.
static func zero() -> BigNum:
	return BigNum.new()


## Creates one.
static func one() -> BigNum:
	return BigNum.from_parts(1.0, 0)


## Builds from a float. NaN, infinities and negative values become zero.
static func from_float(value: float) -> BigNum:
	var result := BigNum.new()
	result.set_float(value)
	return result


## Builds from mantissa and exponent, normalizing them.
static func from_parts(m: float, e: int) -> BigNum:
	var result := BigNum.new()
	result.mantissa = m
	result.exponent = e
	result._normalize()
	return result


## Parses "15", "0.1", "1.2e11", "3e400". Invalid strings give zero (see `is_valid_string`).
static func from_string(text: String) -> BigNum:
	var parts: PackedStringArray = text.strip_edges().to_lower().split("e")
	if not is_valid_string(text):
		return BigNum.new()
	var m: float = parts[0].to_float()
	var e: int = 0
	if parts.size() == 2:
		e = parts[1].to_int()
	return from_parts(m, e)


## True when `text` is a non-negative decimal number, optionally with an integer exponent.
static func is_valid_string(text: String) -> bool:
	var parts: PackedStringArray = text.strip_edges().to_lower().split("e")
	if parts.is_empty() or parts.size() > 2:
		return false
	if not parts[0].is_valid_float() or parts[0].begins_with("-"):
		return false
	if parts.size() == 2 and not parts[1].is_valid_int():
		return false
	return parts[0].to_float() >= 0.0


## Restores a value written by `to_dict`. Malformed data gives zero.
static func from_dict(data: Dictionary) -> BigNum:
	var m: Variant = data.get("m", 0.0)
	var e: Variant = data.get("e", 0)
	var m_ok: bool = typeof(m) == TYPE_FLOAT or typeof(m) == TYPE_INT
	var e_ok: bool = typeof(e) == TYPE_FLOAT or typeof(e) == TYPE_INT
	if not m_ok or not e_ok:
		return BigNum.new()
	return from_parts(float(m), int(e))


## Serializes to {"m": mantissa, "e": exponent}.
func to_dict() -> Dictionary:
	return {"m": mantissa, "e": exponent}


## Returns an independent copy.
func copy() -> BigNum:
	var result := BigNum.new()
	result.mantissa = mantissa
	result.exponent = exponent
	return result


## Overwrites this value with `other` (no allocation).
func set_to(other: BigNum) -> void:
	mantissa = other.mantissa
	exponent = other.exponent


## Overwrites this value with a float (no allocation).
func set_float(value: float) -> void:
	if is_nan(value) or value <= 0.0:
		mantissa = 0.0
		exponent = 0
		return
	if is_inf(value):
		value = FLOAT_MAX
	mantissa = value
	exponent = 0
	_normalize()


## True for zero.
func is_zero() -> bool:
	return mantissa <= 0.0


## Converts to float, clamped to the finite float range.
func to_float() -> float:
	if is_zero():
		return 0.0
	if exponent > 308:
		return FLOAT_MAX
	if exponent < -323:
		return 0.0
	var value: float = mantissa * pow(10.0, exponent)
	if is_inf(value):
		return FLOAT_MAX
	return value


## Base-10 logarithm. Zero gives -INF.
func log10() -> float:
	if is_zero():
		return -INF
	return log(mantissa) / log(10.0) + exponent


## Sum.
func add(other: BigNum) -> BigNum:
	var result: BigNum = copy()
	result.add_in_place(other)
	return result


## Adds `other` to this value (no allocation).
func add_in_place(other: BigNum) -> void:
	add_scaled_in_place(other, 1.0)


## Adds `other * factor` to this value (no allocation). Used by the tick: hashes += rate * dt.
## Non-positive factors are ignored.
func add_scaled_in_place(other: BigNum, factor: float) -> void:
	if other.is_zero() or factor <= 0.0:
		return
	var om: float = other.mantissa * factor
	var oe: int = other.exponent
	if om < 1.0 or om >= 10.0:
		var om_shift: int = floori(log(om) / log(10.0))
		om = om / pow(10.0, om_shift)
		oe += om_shift
	if is_zero():
		mantissa = om
		exponent = oe
		_normalize()
		return
	if absi(exponent) < FAST_PATH_EXPONENT and absi(oe) < FAST_PATH_EXPONENT:
		var sum: float = mantissa * pow(10.0, exponent) + om * pow(10.0, oe)
		mantissa = sum
		exponent = 0
		_normalize()
		return
	var diff: int = exponent - oe
	if diff > PRECISION_DIGITS:
		return
	if diff < -PRECISION_DIGITS:
		mantissa = om
		exponent = oe
		_normalize()
		return
	if diff >= 0:
		mantissa = mantissa + om * pow(10.0, -diff)
	else:
		mantissa = om + mantissa * pow(10.0, diff)
		exponent = oe
	_normalize()


## Difference, saturating at zero when `other` is larger.
func sub(other: BigNum) -> BigNum:
	var result: BigNum = copy()
	result.sub_in_place(other)
	return result


## Subtracts `other` from this value, saturating at zero (no allocation).
func sub_in_place(other: BigNum) -> void:
	if other.is_zero():
		return
	if le(other):
		mantissa = 0.0
		exponent = 0
		return
	var diff: int = exponent - other.exponent
	if diff > PRECISION_DIGITS:
		return
	mantissa = mantissa - other.mantissa * pow(10.0, -diff)
	_normalize()


## Product.
func mul(other: BigNum) -> BigNum:
	if is_zero() or other.is_zero():
		return BigNum.new()
	return from_parts(mantissa * other.mantissa, exponent + other.exponent)


## Product with a non-negative float.
func mul_float(factor: float) -> BigNum:
	var result: BigNum = copy()
	result.mul_float_in_place(factor)
	return result


## Multiplies this value by a non-negative float (no allocation). Negative or NaN gives zero.
func mul_float_in_place(factor: float) -> void:
	if is_zero():
		return
	if is_nan(factor) or factor <= 0.0:
		mantissa = 0.0
		exponent = 0
		return
	if is_inf(factor):
		factor = FLOAT_MAX
	mantissa *= factor
	_normalize()


## Quotient. Division by zero gives zero (callers must guard; documented, not an error).
func div(other: BigNum) -> BigNum:
	if is_zero() or other.is_zero():
		return BigNum.new()
	return from_parts(mantissa / other.mantissa, exponent - other.exponent)


## Raises to a real power. 0^0 = 1; 0^p = 0 for p > 0.
func pow_float(power: float) -> BigNum:
	if is_zero():
		return BigNum.one() if is_zero_approx(power) else BigNum.new()
	var total_log: float = log10() * power
	var e: float = floorf(total_log)
	var exponent_limit: float = 9.0e15
	if e > exponent_limit:
		e = exponent_limit
	if e < -exponent_limit:
		return BigNum.new()
	return from_parts(pow(10.0, total_log - e), int(e))


## Rounds down to an integer.
func floor() -> BigNum:
	if is_zero() or exponent >= PRECISION_DIGITS:
		return copy()
	if exponent < 0:
		return BigNum.new()
	return from_float(floorf(to_float()))


## Three-way comparison: -1, 0 or 1.
func cmp(other: BigNum) -> int:
	var a_zero: bool = is_zero()
	var b_zero: bool = other.is_zero()
	if a_zero or b_zero:
		return int(b_zero) - int(a_zero)
	if exponent != other.exponent:
		return 1 if exponent > other.exponent else -1
	return int(mantissa > other.mantissa) - int(mantissa < other.mantissa)


## Less than.
func lt(other: BigNum) -> bool:
	return cmp(other) < 0


## Less than or equal.
func le(other: BigNum) -> bool:
	return cmp(other) <= 0


## Greater than.
func gt(other: BigNum) -> bool:
	return cmp(other) > 0


## Greater than or equal.
func ge(other: BigNum) -> bool:
	return cmp(other) >= 0


## Exact equality of normalized representations.
func eq(other: BigNum) -> bool:
	return cmp(other) == 0


## Equality within a relative tolerance (default 1e-9).
func approx_eq(other: BigNum, relative_tolerance: float = 1e-9) -> bool:
	if is_zero() or other.is_zero():
		return is_zero() and other.is_zero()
	var diff: int = exponent - other.exponent
	if absi(diff) > 1:
		return false
	var a: float = mantissa * pow(10.0, diff)
	return absf(a - other.mantissa) <= relative_tolerance * maxf(a, other.mantissa)


func _to_string() -> String:
	if is_zero():
		return "0"
	return "%se%d" % [String.num(mantissa, 6), exponent]


func _normalize() -> void:
	if is_nan(mantissa) or mantissa <= 0.0:
		mantissa = 0.0
		exponent = 0
		return
	if is_inf(mantissa):
		mantissa = 9.999999999999999
		return
	if mantissa >= 1.0 and mantissa < 10.0:
		return
	var shift: int = floori(log(mantissa) / log(10.0))
	# Two steps so 10^shift never overflows for denormal or near-max inputs.
	var half: int = shift / 2
	mantissa = mantissa / pow(10.0, half) / pow(10.0, shift - half)
	exponent += shift
	# Correct floating-point drift at decade boundaries.
	if mantissa >= 10.0:
		mantissa /= 10.0
		exponent += 1
	elif mantissa < 1.0:
		mantissa *= 10.0
		exponent -= 1
