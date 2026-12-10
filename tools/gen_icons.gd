class_name IconGenerator
extends SceneTree
## Generates the 1024x1024 app icon and the launch screen image.
##
## Usage: godot --headless -s tools/gen_icons.gd
## If a custom source image exists (see SOURCE_CANDIDATES), it is center-cropped to a square,
## flattened onto an opaque background and scaled to 1024x1024. Otherwise a procedural
## placeholder is drawn. Writes res://assets/icons/icon.png (opaque RGB); the iOS exporter
## derives every other required size from it.
## The launch image (res://assets/icons/splash.png, used by the boot splash and the iOS launch
## storyboard) is always procedural: the ">_" glyph over a pixel-font "NULLROUTE".
## Alternate home-screen icons (Phase 8.4) are always procedural too, one per icon item of
## data/black_market.json, named after the item's icon id:
##   ALT_DIR/<id>.png               ALT_PREVIEW_SIZE preview shown by the game (committed)
##   ALT_FULL_DIR/<id>.png          SIZE icon for the iOS asset catalog (build output, also used
##                                  as the dark-appearance icon, so iOS does not darken it)
##   ALT_FULL_DIR/<id>_tinted.png   SIZE monochrome glyph that iOS tints in the Tinted appearance
## tools/ci/add_alt_icons.sh turns ALT_FULL_DIR into app icon sets of the exported Xcode project.

const OUTPUT_PATH: String = "res://assets/icons/icon.png"
const ALT_DIR: String = "res://assets/icons/alt"
const ALT_FULL_DIR: String = "res://build/icons/alt"
## Size of the in-game previews (the iPhone home-screen icon at @3x).
const ALT_PREVIEW_SIZE: int = 180
## Ring style: radius and thickness in 1024-pixel units, drawn in RING_CELL squares.
const RING_RADIUS: float = 440.0
const RING_HALF_WIDTH: float = 22.0
const RING_CELL: int = 16
## Ring style: the glyph is drawn smaller (pixels per glyph cell) so it clears the ring.
const RING_GLYPH_CELL: int = 44
## Center of the glyph's drawn pixels, in glyph cells (columns 2-13, rows 4-11).
const GLYPH_CENTER: Vector2i = Vector2i(8, 8)
const SPLASH_PATH: String = "res://assets/icons/splash.png"
## Base viewport size (project.godot), so the splash maps 1:1 on the reference iPhone.
const SPLASH_SIZE: Vector2i = Vector2i(1179, 2556)
## Pixel size of the glyph and of the title letters on the splash.
const SPLASH_GLYPH_CELL: int = 18
const SPLASH_TEXT_CELL: int = 12
const SPLASH_TITLE: String = "NULLROUTE"
## 5x7 pixel letters for the title.
const LETTERS: Dictionary[String, Array] = {
	"N": ["#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#", "#...#"],
	"U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
	"R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
	"O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
	"E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
}
const SOURCE_CANDIDATES: Array[String] = [
	"res://assets/icons/source/icon_source.png",
	"res://assets/icons/source/icon_source.jpg",
]
const SIZE: int = 1024
const GRID: int = 16
const BACKGROUND: Color = Color("#050A06")
const PANEL: Color = Color("#0A140D")
const ACCENT: Color = Color("#39FF6A")
## 16x16 pixel-art glyph: a ">_" prompt. "#" = accent pixel.
const GLYPH: Array[String] = [
	"................",
	"................",
	"................",
	"................",
	"..##............",
	"...##...........",
	"....##..........",
	".....##.........",
	"....##..........",
	"...##...........",
	"..##....######..",
	"........######..",
	"................",
	"................",
	"................",
	"................",
]


func _init() -> void:
	var image: Image = null
	for candidate: String in SOURCE_CANDIDATES:
		if FileAccess.file_exists(candidate):
			var source: Image = Image.load_from_file(ProjectSettings.globalize_path(candidate))
			if source == null or source.is_empty():
				printerr("gen_icons: cannot read %s" % candidate)
				quit(1)
				return
			image = build_icon_from(source)
			print("gen_icons: using custom source %s" % candidate)
			break
	if image == null:
		image = build_icon()
		print("gen_icons: no custom source, drawing the placeholder")
	var path: String = ProjectSettings.globalize_path(OUTPUT_PATH)
	var err: Error = image.save_png(path)
	if err != OK:
		printerr("gen_icons: failed to save %s: %s" % [path, error_string(err)])
		quit(1)
		return
	print("gen_icons: wrote %s" % OUTPUT_PATH)
	var splash_path: String = ProjectSettings.globalize_path(SPLASH_PATH)
	err = build_splash().save_png(splash_path)
	if err != OK:
		printerr("gen_icons: failed to save %s: %s" % [splash_path, error_string(err)])
		quit(1)
		return
	print("gen_icons: wrote %s" % SPLASH_PATH)
	if not write_alt_icons():
		quit(1)
		return
	# CI checks for this line: Godot exits with 0 even when this script fails to parse.
	print("gen_icons: done")
	quit(0)


## Writes the previews and the full-size icons of every icon item, and removes previews no item
## names any more (ALT_FULL_DIR is rebuilt from scratch).
static func write_alt_icons() -> bool:
	var content: ContentDB = ContentDB.load_from_dir("res://data")
	if not content.is_valid():
		printerr("gen_icons: invalid data: %s" % ", ".join(content.errors))
		return false
	var full_dir: String = ProjectSettings.globalize_path(ALT_FULL_DIR)
	for file: String in DirAccess.get_files_at(full_dir):
		DirAccess.remove_absolute(full_dir.path_join(file))
	DirAccess.make_dir_recursive_absolute(full_dir)
	# Build output: keep Godot from importing it.
	FileAccess.open(full_dir.path_join(".gdignore"), FileAccess.WRITE).close()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ALT_DIR))
	var written: PackedStringArray = []
	for item: MarketItemDef in content.market_items:
		if item.kind != MarketItemDef.KIND_ICON:
			continue
		var full: Image = build_alt_icon(item)
		var preview: Image = full.duplicate() as Image
		preview.resize(ALT_PREVIEW_SIZE, ALT_PREVIEW_SIZE, Image.INTERPOLATE_LANCZOS)
		var outputs: Dictionary[String, Image] = {
			alt_icon_path(item.icon): preview,
			ALT_FULL_DIR.path_join(item.icon + ".png"): full,
			ALT_FULL_DIR.path_join(item.icon + "_tinted.png"): build_tinted_icon(item),
		}
		for path: String in outputs:
			var err: Error = outputs[path].save_png(ProjectSettings.globalize_path(path))
			if err != OK:
				printerr("gen_icons: failed to save %s: %s" % [path, error_string(err)])
				return false
			print("gen_icons: wrote %s" % path)
		written.append(alt_icon_path(item.icon).get_file())
	for file: String in DirAccess.get_files_at(ALT_DIR):
		var png: String = file.trim_suffix(".import")
		if png.get_extension() == "png" and not written.has(png):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(ALT_DIR.path_join(file)))
			print("gen_icons: removed %s" % file)
	return true


## Path of the alternate icon `icon_id` (also read by the Settings screen).
static func alt_icon_path(icon_id: String) -> String:
	return ALT_DIR.path_join(icon_id + ".png")


## The full-size icon of an icon item.
static func build_alt_icon(item: MarketItemDef) -> Image:
	var colors: Dictionary[String, Color] = item.icon_colors
	return build_icon_with(colors["background"], colors["panel"], colors["accent"], item.icon_style)


## The Tinted-appearance icon of an icon item: its drawing in white on black (iOS uses the
## brightness and applies the player's tint).
static func build_tinted_icon(item: MarketItemDef) -> Image:
	return build_icon_with(Color.BLACK, Color.BLACK, Color.WHITE, item.icon_style)


## Builds the launch image: background, the ">_" glyph and the title, centered.
static func build_splash() -> Image:
	var image: Image = Image.create_empty(SPLASH_SIZE.x, SPLASH_SIZE.y, false, Image.FORMAT_RGB8)
	image.fill(BACKGROUND)
	var glyph_side: int = GRID * SPLASH_GLYPH_CELL
	var letter_w: int = 6 * SPLASH_TEXT_CELL
	var title_w: int = SPLASH_TITLE.length() * letter_w - SPLASH_TEXT_CELL
	var gap: int = 3 * SPLASH_TEXT_CELL
	var total_h: int = glyph_side + gap + 7 * SPLASH_TEXT_CELL
	var top: int = (SPLASH_SIZE.y - total_h) / 2
	var glyph_origin := Vector2i((SPLASH_SIZE.x - glyph_side) / 2, top)
	for row: int in GLYPH.size():
		for col: int in GLYPH[row].length():
			if GLYPH[row][col] == "#":
				var at: Vector2i = glyph_origin + Vector2i(col, row) * SPLASH_GLYPH_CELL
				image.fill_rect(Rect2i(at, Vector2i.ONE * SPLASH_GLYPH_CELL), ACCENT)
	var text_origin := Vector2i((SPLASH_SIZE.x - title_w) / 2, top + glyph_side + gap)
	for i: int in SPLASH_TITLE.length():
		var rows: Array = LETTERS[SPLASH_TITLE[i]]
		for row: int in rows.size():
			var line: String = rows[row]
			for col: int in line.length():
				if line[col] == "#":
					var cell := Vector2i(i * 6 + col, row) * SPLASH_TEXT_CELL
					image.fill_rect(
						Rect2i(text_origin + cell, Vector2i.ONE * SPLASH_TEXT_CELL), ACCENT
					)
	return image


## Builds the procedural 1024x1024 placeholder icon.
static func build_icon() -> Image:
	return build_icon_with(BACKGROUND, PANEL, ACCENT, MarketItemDef.ICON_STYLE_GLYPH)


## The procedural icon in any colors: background, an inset panel, then (ring style) a ring and
## the ">_" glyph in `accent`. Opaque RGB, SIZE x SIZE.
static func build_icon_with(background: Color, panel: Color, accent: Color, style: String) -> Image:
	var image: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	image.fill(background)
	var cell: int = SIZE / GRID
	image.fill_rect(Rect2i(cell, cell, SIZE - 2 * cell, SIZE - 2 * cell), panel)
	if style == MarketItemDef.ICON_STYLE_RING:
		var center := Vector2(SIZE, SIZE) / 2.0
		for y: int in range(0, SIZE, RING_CELL):
			for x: int in range(0, SIZE, RING_CELL):
				var at := Vector2(x, y) + Vector2.ONE * (RING_CELL / 2.0)
				if absf(at.distance_to(center) - RING_RADIUS) <= RING_HALF_WIDTH:
					image.fill_rect(Rect2i(x, y, RING_CELL, RING_CELL), accent)
	var glyph_cell: int = RING_GLYPH_CELL if style == MarketItemDef.ICON_STYLE_RING else cell
	var origin: Vector2i = Vector2i(SIZE, SIZE) / 2 - GLYPH_CENTER * glyph_cell
	for row: int in GLYPH.size():
		var line: String = GLYPH[row]
		for col: int in line.length():
			if line[col] == "#":
				var at: Vector2i = origin + Vector2i(col, row) * glyph_cell
				image.fill_rect(Rect2i(at, Vector2i.ONE * glyph_cell), accent)
	return image


## Turns any image into an opaque 1024x1024 RGB icon (center crop, flatten, scale).
## Upscaling goes through a nearest-neighbour integer step first so pixel art stays crisp.
static func build_icon_from(source: Image) -> Image:
	var image: Image = source.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var side: int = mini(image.get_width(), image.get_height())
	var origin := Vector2i((image.get_width() - side) / 2, (image.get_height() - side) / 2)
	image = image.get_region(Rect2i(origin, Vector2i(side, side)))
	var flat: Image = Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	flat.fill(BACKGROUND)
	flat.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
	if side < SIZE:
		var factor: int = ceili(float(SIZE) / float(side))
		flat.resize(side * factor, side * factor, Image.INTERPOLATE_NEAREST)
	if flat.get_width() != SIZE:
		flat.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	flat.convert(Image.FORMAT_RGB8)
	return flat
