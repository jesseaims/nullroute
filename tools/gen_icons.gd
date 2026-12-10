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

const OUTPUT_PATH: String = "res://assets/icons/icon.png"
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
	quit(0)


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
	var image: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	image.fill(BACKGROUND)
	var cell: int = SIZE / GRID
	image.fill_rect(Rect2i(cell, cell, SIZE - 2 * cell, SIZE - 2 * cell), PANEL)
	for row: int in GLYPH.size():
		var line: String = GLYPH[row]
		for col: int in line.length():
			if line[col] == "#":
				image.fill_rect(Rect2i(col * cell, row * cell, cell, cell), ACCENT)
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
