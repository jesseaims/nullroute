extends GutTest

const SHORT: NumberFormat.Mode = NumberFormat.Mode.SHORT
const SCI: NumberFormat.Mode = NumberFormat.Mode.SCIENTIFIC
const ENG: NumberFormat.Mode = NumberFormat.Mode.ENGINEERING


func _f(text: String, mode: NumberFormat.Mode = SHORT, sep: String = ".") -> String:
	return NumberFormat.format(BigNum.from_string(text), mode, sep)


func test_zero() -> void:
	assert_eq(_f("0"), "0")
	assert_eq(_f("0", SCI), "0")


func test_plain_values_below_thousand() -> void:
	assert_eq(_f("1"), "1")
	assert_eq(_f("15"), "15")
	assert_eq(_f("999"), "999")
	assert_eq(_f("12.34"), "12.3")
	assert_eq(_f("1.5"), "1.5")
	assert_eq(_f("0.1"), "0.1")
	assert_eq(_f("0.125"), "0.125")
	assert_eq(_f("0.00123"), "0.00123")


func test_plain_values_ignore_mode() -> void:
	assert_eq(_f("123", SCI), "123")
	assert_eq(_f("123", ENG), "123")


func test_tiny_values_use_scientific() -> void:
	assert_eq(_f("0.000123"), "1.23e-4")


func test_short_suffixes() -> void:
	assert_eq(_f("1000"), "1.00K")
	assert_eq(_f("1234"), "1.23K")
	assert_eq(_f("12345"), "12.3K")
	assert_eq(_f("123456"), "123K")
	assert_eq(_f("4.56e6"), "4.56M")
	assert_eq(_f("7.89e9"), "7.89B")
	assert_eq(_f("1e12"), "1.00T")
	assert_eq(_f("1e15"), "1.00Qa")
	assert_eq(_f("1e18"), "1.00Qi")
	assert_eq(_f("1e21"), "1.00Sx")
	assert_eq(_f("1e24"), "1.00Sp")
	assert_eq(_f("1e27"), "1.00Oc")
	assert_eq(_f("1e30"), "1.00No")
	assert_eq(_f("1e33"), "1.00Dc")
	assert_eq(_f("999e33"), "999Dc")


func test_short_switches_to_scientific_after_last_suffix() -> void:
	assert_eq(_f("1e36"), "1.00e36")
	assert_eq(_f("4.56e1234"), "4.56e1234")


func test_rounding_carry_never_shows_1000() -> void:
	assert_eq(_f("999.96"), "1.00K")
	assert_eq(_f("999449"), "999K")
	assert_eq(_f("999949"), "1.00M")
	assert_eq(_f("999.9e3"), "1.00M")
	assert_eq(_f("99.96e3"), "100K")
	assert_eq(_f("9.996e2"), "1.00K")
	assert_eq(_f("999.99e33"), "1.00e36")
	assert_eq(_f("9.999e45", SCI), "1.00e46")
	assert_eq(_f("999.9e42", ENG), "1.00e45")


func test_scientific() -> void:
	assert_eq(_f("1234", SCI), "1.23e3")
	assert_eq(_f("1.23e45", SCI), "1.23e45")
	assert_eq(_f("5e1000", SCI), "5.00e1000")


func test_engineering() -> void:
	assert_eq(_f("1234", ENG), "1.23e3")
	assert_eq(_f("12345", ENG), "12.3e3")
	assert_eq(_f("123456", ENG), "123e3")
	assert_eq(_f("1.234e44", ENG), "123e42")
	assert_eq(_f("1.234e45", ENG), "1.23e45")


func test_decimal_separator() -> void:
	assert_eq(_f("1234", SHORT, ","), "1,23K")
	assert_eq(_f("12.34", SHORT, ","), "12,3")
	assert_eq(_f("1234", SCI, ","), "1,23e3")
	assert_eq(_f("123456", SHORT, ","), "123K")
	assert_eq(NumberFormat.decimal_separator_for("it"), ",")
	assert_eq(NumberFormat.decimal_separator_for("it_IT"), ",")
	assert_eq(NumberFormat.decimal_separator_for("en"), ".")


func test_rate() -> void:
	var rate: BigNum = BigNum.from_string("1234")
	assert_eq(NumberFormat.format_rate(rate), "1.23K/s")
	assert_eq(NumberFormat.format_rate(BigNum.from_string("0.1"), SHORT, ","), "0,1/s")


func test_always_three_significant_digits_property() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i: int in 300:
		var value: BigNum = BigNum.from_parts(rng.randf_range(1.0, 10.0), rng.randi_range(3, 35))
		var text: String = _f(value.to_string())
		var digits_only: String = ""
		for c: String in text:
			if c >= "0" and c <= "9":
				digits_only += c
		assert_eq(digits_only.length(), 3, "%s -> %s" % [value, text])


func test_format_duration() -> void:
	assert_eq(NumberFormat.format_duration(0.0), "0:00")
	assert_eq(NumberFormat.format_duration(41.2), "0:42")
	assert_eq(NumberFormat.format_duration(3599.0), "59:59")
	assert_eq(NumberFormat.format_duration(3600.0), "1:00:00")
	assert_eq(NumberFormat.format_duration(90061.0, "g"), "1g 01h")
	assert_eq(NumberFormat.format_duration(INF), "--:--")
	assert_eq(NumberFormat.format_duration(-1.0), "--:--")
	assert_eq(NumberFormat.format_duration(NAN), "--:--")
