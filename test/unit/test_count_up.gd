extends GutTest


func test_small_changes_show_at_once() -> void:
	var count := CountUp.new()
	count.set_target(BigNum.from_float(100.0))
	assert_false(count.animating(), "the first value is shown at once")
	count.set_target(BigNum.from_float(110.0))
	assert_false(count.animating())
	assert_almost_eq(count.advance(0.1).to_float(), 110.0, 0.001)
	count.set_target(BigNum.from_float(5.0))
	assert_almost_eq(count.shown().to_float(), 5.0, 0.001, "spending shows at once")


func test_jump_counts_up_and_lands() -> void:
	var count := CountUp.new()
	count.set_target(BigNum.from_float(1000.0))
	count.set_target(BigNum.from_float(1e9))
	assert_true(count.animating())
	var halfway: float = count.advance(count.duration_s / 2.0).to_float()
	assert_gt(halfway, 1000.0)
	assert_lt(halfway, 1e9)
	count.set_target(BigNum.from_float(2e9))
	assert_almost_eq(count.advance(count.duration_s).to_float(), 2e9, 1.0, "retargets")
	assert_false(count.animating())


func test_disabled_and_snap() -> void:
	var count := CountUp.new()
	count.enabled = false
	count.set_target(BigNum.from_float(10.0))
	count.set_target(BigNum.from_float(1e6))
	assert_false(count.animating())
	count.enabled = true
	count.set_target(BigNum.from_float(1e12))
	count.snap(BigNum.from_float(3.0))
	assert_false(count.animating())
	assert_almost_eq(count.shown().to_float(), 3.0, 0.0001)


func test_lerp_log() -> void:
	var a := BigNum.from_float(100.0)
	var b := BigNum.from_string("1e6")
	assert_almost_eq(CountUp.lerp_log(a, b, 0.5).to_float(), 1e4, 0.01)
	assert_almost_eq(CountUp.lerp_log(a, b, 0.0).to_float(), 100.0, 0.0001)
	assert_true(CountUp.lerp_log(a, b, 1.0).eq(b))
	assert_almost_eq(CountUp.lerp_log(BigNum.zero(), b, 0.5).to_float(), 1000.0, 0.01)
	assert_true(CountUp.lerp_log(a, BigNum.zero(), 0.5).is_zero())
	assert_almost_eq(CountUp.ease_out(0.0), 0.0, 0.0001)
	assert_almost_eq(CountUp.ease_out(1.0), 1.0, 0.0001)
	assert_gt(CountUp.ease_out(0.5), 0.5)
