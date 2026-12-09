extends GutTest
## Tests for headless tool helpers.


func test_icon_is_opaque_1024() -> void:
	var image: Image = IconGenerator.build_icon()
	assert_eq(image.get_width(), 1024)
	assert_eq(image.get_height(), 1024)
	assert_eq(image.detect_alpha(), Image.ALPHA_NONE, "iOS icons must be opaque")


func test_real_data_files_are_valid() -> void:
	var errors: PackedStringArray = DataValidator.validate_project(
		"res://data", "res://i18n/strings.csv"
	)
	assert_eq(errors.size(), 0, ", ".join(errors))


func test_custom_source_becomes_opaque_1024_square() -> void:
	var source: Image = Image.create_empty(300, 200, false, Image.FORMAT_RGBA8)
	source.fill(Color(1, 0, 0, 0.5))
	var icon: Image = IconGenerator.build_icon_from(source)
	assert_eq(icon.get_size(), Vector2i(1024, 1024))
	assert_eq(icon.get_format(), Image.FORMAT_RGB8)
	assert_eq(icon.detect_alpha(), Image.ALPHA_NONE)


func test_custom_source_larger_than_icon_is_downscaled() -> void:
	var source: Image = Image.create_empty(2048, 2048, false, Image.FORMAT_RGB8)
	source.fill(Color(0, 0, 1))
	var icon: Image = IconGenerator.build_icon_from(source)
	assert_eq(icon.get_size(), Vector2i(1024, 1024))
	assert_true(icon.get_pixel(512, 512).is_equal_approx(Color(0, 0, 1)))
