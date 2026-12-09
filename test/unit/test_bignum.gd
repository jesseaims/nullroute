extends GutTest


func _b(text: String) -> BigNum:
	return BigNum.from_string(text)


func test_zero_and_one() -> void:
	assert_true(BigNum.zero().is_zero())
	assert_false(BigNum.one().is_zero())
	assert_almost_eq(BigNum.one().to_float(), 1.0, 1e-12)


func test_normalization_keeps_mantissa_in_range() -> void:
	var values: Array[float] = [0.001, 0.1, 1.0, 9.99, 10.0, 123.0, 1e15, 5e300]
	for value: float in values:
		var b: BigNum = BigNum.from_float(value)
		assert_true(b.mantissa >= 1.0 and b.mantissa < 10.0, "mantissa of %s" % value)
		assert_almost_eq(b.to_float(), value, absf(value) * 1e-12)


func test_from_parts_normalizes() -> void:
	var b: BigNum = BigNum.from_parts(123.0, 5)
	assert_almost_eq(b.mantissa, 1.23, 1e-12)
	assert_eq(b.exponent, 7)


func test_negative_and_nan_clamp_to_zero() -> void:
	assert_true(BigNum.from_float(-5.0).is_zero())
	assert_true(BigNum.from_float(NAN).is_zero())
	assert_true(BigNum.from_parts(-1.0, 10).is_zero())


func test_infinity_clamps_to_float_max() -> void:
	assert_almost_eq(BigNum.from_float(INF).to_float(), BigNum.FLOAT_MAX, 1e295)


func test_from_string_variants() -> void:
	assert_almost_eq(_b("15").to_float(), 15.0, 1e-9)
	assert_almost_eq(_b("0.1").to_float(), 0.1, 1e-12)
	assert_almost_eq(_b("1.2e11").to_float(), 1.2e11, 1.0)
	var huge: BigNum = _b("3e400")
	assert_almost_eq(huge.mantissa, 3.0, 1e-12)
	assert_eq(huge.exponent, 400)
	assert_almost_eq(_b(" 2E3 ").to_float(), 2000.0, 1e-9)


func test_is_valid_string() -> void:
	assert_true(BigNum.is_valid_string("15"))
	assert_true(BigNum.is_valid_string("1.2e11"))
	assert_true(BigNum.is_valid_string("0"))
	assert_false(BigNum.is_valid_string(""))
	assert_false(BigNum.is_valid_string("abc"))
	assert_false(BigNum.is_valid_string("-5"))
	assert_false(BigNum.is_valid_string("1e2e3"))
	assert_false(BigNum.is_valid_string("1e2.5"))
	assert_true(_b("garbage").is_zero())


func test_add_small_and_mixed_exponents() -> void:
	assert_almost_eq(_b("1.5").add(_b("2.25")).to_float(), 3.75, 1e-12)
	assert_almost_eq(_b("999").add(_b("1")).to_float(), 1000.0, 1e-9)
	var big: BigNum = _b("1e400").add(_b("2e399"))
	assert_almost_eq(big.mantissa, 1.2, 1e-12)
	assert_eq(big.exponent, 400)


func test_add_ignores_negligible_operand() -> void:
	var big: BigNum = _b("1e400")
	assert_true(big.add(_b("1")).eq(big))
	assert_true(_b("1").add(big).eq(big))


func test_add_with_zero() -> void:
	assert_true(BigNum.zero().add(_b("5")).eq(_b("5")))
	assert_true(_b("5").add(BigNum.zero()).eq(_b("5")))


func test_add_scaled_in_place() -> void:
	var total: BigNum = _b("10")
	total.add_scaled_in_place(_b("3"), 0.5)
	assert_almost_eq(total.to_float(), 11.5, 1e-12)
	total.add_scaled_in_place(_b("1e500"), 1e5)
	assert_eq(total.exponent, 505)
	var unchanged: BigNum = _b("7")
	unchanged.add_scaled_in_place(_b("3"), -1.0)
	assert_almost_eq(unchanged.to_float(), 7.0, 1e-12)


func test_sub_saturates_at_zero() -> void:
	assert_true(_b("5").sub(_b("10")).is_zero())
	assert_true(_b("5").sub(_b("5")).is_zero())
	assert_almost_eq(_b("10").sub(_b("4")).to_float(), 6.0, 1e-12)


func test_sub_cancellation_renormalizes() -> void:
	var result: BigNum = _b("1.000001e50").sub(_b("1e50"))
	# Float cancellation loses digits; the result must still be normalized and close to 1e44.
	assert_true(result.mantissa >= 1.0 and result.mantissa < 10.0)
	assert_true(result.approx_eq(_b("1e44"), 1e-6), str(result))


func test_sub_negligible_operand() -> void:
	var big: BigNum = _b("1e400")
	assert_true(big.sub(_b("1")).eq(big))


func test_mul_and_div() -> void:
	assert_almost_eq(_b("4").mul(_b("2.5")).to_float(), 10.0, 1e-12)
	var huge: BigNum = _b("5e300").mul(_b("4e300"))
	assert_almost_eq(huge.mantissa, 2.0, 1e-12)
	assert_eq(huge.exponent, 601)
	assert_almost_eq(_b("1e10").div(_b("4")).to_float(), 2.5e9, 1e-3)
	assert_true(_b("5").div(BigNum.zero()).is_zero())
	assert_true(BigNum.zero().mul(_b("1e500")).is_zero())


func test_mul_float() -> void:
	assert_almost_eq(_b("2").mul_float(1.5).to_float(), 3.0, 1e-12)
	assert_true(_b("2").mul_float(-1.0).is_zero())
	assert_true(_b("2").mul_float(0.0).is_zero())


func test_pow_float() -> void:
	assert_almost_eq(_b("2").pow_float(10.0).to_float(), 1024.0, 1e-9)
	assert_almost_eq(_b("1e12").pow_float(0.5).to_float(), 1e6, 1e-3)
	var big: BigNum = _b("1.15").pow_float(5000.0)
	assert_almost_eq(big.log10(), 5000.0 * log(1.15) / log(10.0), 1e-6)
	assert_true(BigNum.zero().pow_float(0.0).eq(BigNum.one()))
	assert_true(BigNum.zero().pow_float(2.0).is_zero())


func test_log10() -> void:
	assert_almost_eq(_b("1000").log10(), 3.0, 1e-12)
	assert_almost_eq(_b("2e500").log10(), 500.0 + log(2.0) / log(10.0), 1e-9)
	assert_eq(BigNum.zero().log10(), -INF)


func test_floor() -> void:
	assert_almost_eq(_b("3.7").floor().to_float(), 3.0, 1e-12)
	assert_true(_b("0.5").floor().is_zero())
	assert_true(_b("1e400").floor().eq(_b("1e400")))
	assert_almost_eq(_b("12345.9").floor().to_float(), 12345.0, 1e-9)


func test_comparisons() -> void:
	assert_true(_b("1").lt(_b("2")))
	assert_true(_b("2").gt(_b("1")))
	assert_true(_b("2").ge(_b("2")))
	assert_true(_b("2").le(_b("2")))
	assert_true(_b("1e10").gt(_b("9e9")))
	assert_true(BigNum.zero().lt(_b("1e-10")))
	assert_eq(BigNum.zero().cmp(BigNum.zero()), 0)
	assert_true(_b("5e400").eq(BigNum.from_parts(50.0, 399)))


func test_approx_eq() -> void:
	assert_true(_b("1").approx_eq(_b("1.0000000001")))
	assert_false(_b("1").approx_eq(_b("1.01")))
	assert_true(_b("9.9999999999e9").approx_eq(_b("1e10")))
	assert_true(BigNum.zero().approx_eq(BigNum.zero()))


func test_to_float_clamps() -> void:
	assert_eq(_b("1e400").to_float(), BigNum.FLOAT_MAX)
	assert_eq(_b("1e-400").to_float(), 0.0)


func test_dict_round_trip() -> void:
	var values: Array[String] = ["0", "0.1", "15", "1.2e11", "7.77e12345"]
	for text: String in values:
		var original: BigNum = _b(text)
		assert_true(BigNum.from_dict(original.to_dict()).eq(original), text)
	assert_true(BigNum.from_dict({"m": "x", "e": 3}).is_zero())


func test_matches_float_math_in_safe_range() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for i: int in 500:
		var a: float = pow(10.0, rng.randf_range(-5.0, 100.0))
		var b: float = pow(10.0, rng.randf_range(-5.0, 100.0))
		var ba: BigNum = BigNum.from_float(a)
		var bb: BigNum = BigNum.from_float(b)
		assert_true(ba.add(bb).approx_eq(BigNum.from_float(a + b), 1e-9), "add %s %s" % [a, b])
		assert_true(ba.mul(bb).approx_eq(BigNum.from_float(a * b), 1e-9), "mul %s %s" % [a, b])
		assert_true(ba.div(bb).approx_eq(BigNum.from_float(a / b), 1e-9), "div %s %s" % [a, b])
		assert_eq(ba.cmp(bb), signi(int(signf(a - b))), "cmp %s %s" % [a, b])
		if a > b * (1.0 + 1e-6):
			assert_true(ba.sub(bb).approx_eq(BigNum.from_float(a - b), 1e-6), "sub %s %s" % [a, b])
