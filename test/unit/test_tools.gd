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


func test_alt_icons_are_opaque_and_full_size() -> void:
	var content: ContentDB = TestContent.economy_db()
	for item_id: String in ["icon_neon", "icon_halo"]:
		var item: MarketItemDef = content.market_item(item_id)
		for icon: Image in [
			IconGenerator.build_alt_icon(item), IconGenerator.build_tinted_icon(item)
		]:
			assert_eq(icon.get_size(), Vector2i.ONE * IconGenerator.SIZE)
			assert_eq(icon.detect_alpha(), Image.ALPHA_NONE, "iOS icons must be opaque")


func test_tinted_icon_is_a_white_drawing_on_black() -> void:
	var item: MarketItemDef = TestContent.economy_db().market_item("icon_neon")
	var tinted: Image = IconGenerator.build_tinted_icon(item)
	var normal: Image = IconGenerator.build_alt_icon(item)
	for y: int in range(0, IconGenerator.SIZE, 32):
		for x: int in range(0, IconGenerator.SIZE, 32):
			var drawn: bool = normal.get_pixel(x, y).is_equal_approx(item.icon_colors["accent"])
			var expected: Color = Color.WHITE if drawn else Color.BLACK
			assert_true(tinted.get_pixel(x, y).is_equal_approx(expected), "%d,%d" % [x, y])


func test_ring_style_draws_a_ring_and_keeps_the_glyph_clear_of_it() -> void:
	var background := Color("#000000")
	var accent := Color("#FFFFFF")
	var ring: Image = IconGenerator.build_icon_with(
		background, Color("#111111"), accent, MarketItemDef.ICON_STYLE_RING
	)
	var top: Vector2i = Vector2i(IconGenerator.SIZE / 2, IconGenerator.SIZE / 2)
	top.y -= int(IconGenerator.RING_RADIUS)
	assert_true(ring.get_pixelv(top).is_equal_approx(accent), "ring at the top")
	var glyph: Image = IconGenerator.build_icon_with(
		background, Color("#111111"), accent, MarketItemDef.ICON_STYLE_GLYPH
	)
	assert_false(glyph.get_pixelv(top).is_equal_approx(accent), "no ring in the glyph style")


func test_default_icon_matches_the_glyph_style_in_the_default_colors() -> void:
	var plain: Image = IconGenerator.build_icon()
	var styled: Image = IconGenerator.build_icon_with(
		IconGenerator.BACKGROUND,
		IconGenerator.PANEL,
		IconGenerator.ACCENT,
		MarketItemDef.ICON_STYLE_GLYPH
	)
	assert_eq(plain.get_data(), styled.get_data())


func test_every_icon_item_has_its_generated_icon() -> void:
	assert_eq(IconGenerator.ALT_DIR, UiBuild.APP_ICON_DIR, "the game reads where the tool writes")
	var content: ContentDB = ContentDB.load_from_dir("res://data")
	var icons: int = 0
	for item: MarketItemDef in content.market_items:
		if item.kind == MarketItemDef.KIND_ICON:
			icons += 1
			var path: String = IconGenerator.alt_icon_path(item.icon)
			assert_true(ResourceLoader.exists(path), "%s: run tools/gen_icons.gd" % path)
	assert_eq(icons, 10)
