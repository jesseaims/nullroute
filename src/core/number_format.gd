class_name NumberFormat
extends RefCounted
## Formats BigNum values for display with 3 significant digits.
##
## Modes: SHORT (1.23K ... 4.56Dc, then scientific), SCIENTIFIC (1.23e45),
## ENGINEERING (exponent multiple of 3: 12.3e45). Values below 1000 are shown plainly with
## trailing zeros trimmed (15, 0.1, 12.3). Rounding carries across tiers (999.96K -> 1.00M).
## The decimal separator is injected (point for English, comma for Italian).

enum Mode { SHORT, SCIENTIFIC, ENGINEERING }

const SHORT_SUFFIXES: Array[String] = [
	"", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"
]
const RATE_SUFFIX: String = "/s"
const UNKNOWN_DURATION: String = "--:--"
const SECONDS_PER_MINUTE: int = 60
const SECONDS_PER_HOUR: int = 3600
const SECONDS_PER_DAY: int = 86400
## Below this exponent small values switch to scientific notation (0.000123 -> 1.23e-4).
const MIN_PLAIN_EXPONENT: int = -3


## Formats `value` in `mode` using `decimal_separator`.
static func format(
	value: BigNum, mode: Mode = Mode.SHORT, decimal_separator: String = "."
) -> String:
	if value.is_zero():
		return "0"
	# Round the mantissa to 3 significant digits, as an integer in [100, 999].
	var digits: int = roundi(value.mantissa * 100.0)
	var exponent: int = value.exponent
	if digits >= 1000:
		digits = 100
		exponent += 1
	var text: String = str(digits)
	if exponent < MIN_PLAIN_EXPONENT:
		return _scientific(text, exponent, decimal_separator)
	if exponent < 3:
		return _plain(text, exponent, decimal_separator)
	match mode:
		Mode.SCIENTIFIC:
			return _scientific(text, exponent, decimal_separator)
		Mode.ENGINEERING:
			return _engineering(text, exponent, decimal_separator)
		_:
			return _short(text, exponent, decimal_separator)


## Formats a per-second rate ("1.23K/s").
static func format_rate(
	value: BigNum, mode: Mode = Mode.SHORT, decimal_separator: String = "."
) -> String:
	return format(value, mode, decimal_separator) + RATE_SUFFIX


## Duration as "m:ss", "h:mm:ss", or "<days><day_suffix> hh h" from one day on; "--:--" when
## unknown (INF, NaN or negative).
static func format_duration(seconds: float, day_suffix: String = "d") -> String:
	if is_nan(seconds) or is_inf(seconds) or seconds < 0.0:
		return UNKNOWN_DURATION
	var total: int = ceili(seconds)
	var days: int = total / SECONDS_PER_DAY
	var hours: int = (total % SECONDS_PER_DAY) / SECONDS_PER_HOUR
	var minutes: int = (total % SECONDS_PER_HOUR) / SECONDS_PER_MINUTE
	var secs: int = total % SECONDS_PER_MINUTE
	if days > 0:
		return "%d%s %02dh" % [days, day_suffix, hours]
	if hours > 0:
		return "%d:%02d:%02d" % [hours, minutes, secs]
	return "%d:%02d" % [minutes, secs]


## Decimal separator for a language code ("it" -> ",", anything else -> ".").
static func decimal_separator_for(language: String) -> String:
	return "," if language.begins_with("it") else "."


static func _plain(digits: String, exponent: int, sep: String) -> String:
	var int_part: String
	var frac_part: String
	if exponent >= 0:
		int_part = digits.substr(0, exponent + 1)
		frac_part = digits.substr(exponent + 1)
	else:
		int_part = "0"
		frac_part = "0".repeat(-exponent - 1) + digits
	frac_part = frac_part.rstrip("0")
	return int_part if frac_part.is_empty() else int_part + sep + frac_part


static func _split(digits: String, int_len: int, sep: String) -> String:
	var frac: String = digits.substr(int_len)
	return digits.substr(0, int_len) + (sep + frac if not frac.is_empty() else "")


static func _scientific(digits: String, exponent: int, sep: String) -> String:
	return "%se%d" % [_split(digits, 1, sep), exponent]


static func _engineering(digits: String, exponent: int, sep: String) -> String:
	var tier_exponent: int = exponent - posmod(exponent, 3)
	return "%se%d" % [_split(digits, exponent - tier_exponent + 1, sep), tier_exponent]


static func _short(digits: String, exponent: int, sep: String) -> String:
	var tier: int = exponent / 3
	if tier >= SHORT_SUFFIXES.size():
		return _scientific(digits, exponent, sep)
	return _split(digits, exponent - tier * 3 + 1, sep) + SHORT_SUFFIXES[tier]
