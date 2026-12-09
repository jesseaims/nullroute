extends GutTest


func test_accumulates_partial_frames() -> void:
	var fs := FixedStep.new(0.1, 1.0)
	assert_eq(fs.advance(0.05), 0)
	assert_eq(fs.advance(0.05), 1)
	assert_eq(fs.advance(0.25), 2)
	assert_eq(fs.advance(0.05), 1)


func test_many_small_frames_add_up_exactly() -> void:
	var fs := FixedStep.new(0.1, 1.0)
	var total: int = 0
	for i: int in 600:
		total += fs.advance(1.0 / 60.0)
	assert_eq(total, 100)


func test_long_frames_are_capped() -> void:
	var fs := FixedStep.new(0.1, 1.0)
	assert_eq(fs.advance(30.0), 10)


func test_invalid_deltas_and_reset() -> void:
	var fs := FixedStep.new(0.1, 1.0)
	assert_eq(fs.advance(-1.0), 0)
	assert_eq(fs.advance(0.0), 0)
	fs.advance(0.09)
	fs.reset()
	assert_eq(fs.advance(0.02), 0)
	assert_eq(FixedStep.new(0.0, 1.0).advance(1.0), 0)
