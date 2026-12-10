extends GutTest


func test_limits_rate() -> void:
	var limiter := RateLimiter.new(10.0)
	assert_true(limiter.allow(0.0))
	assert_false(limiter.allow(0.05))
	assert_true(limiter.allow(0.1))
	assert_false(limiter.allow(0.15))
	var allowed: int = 0
	for i: int in 100:
		if limiter.allow(1.0 + i * 0.01):
			allowed += 1
	assert_eq(allowed, 10, "one second of calls lets 10 through")


func test_reset() -> void:
	var limiter := RateLimiter.new(1.0)
	assert_true(limiter.allow(5.0))
	assert_false(limiter.allow(5.5))
	limiter.reset()
	assert_true(limiter.allow(5.5))


func test_first_call_always_allowed() -> void:
	assert_true(RateLimiter.new(0.0).allow(-100.0))
