class_name IconGenerator
extends SceneTree
## Generates the 1024x1024 app icon.
##
## Usage: godot --headless -s tools/gen_icons.gd
## If a custom source image exists (see SOURCE_CANDIDATES), it is center-cropped to a square,
## flattened onto an opaque background and scaled to 1024x1024. Otherwise a procedural
## placeholder is drawn. Writes res://assets/icons/icon.png (opaque RGB); the iOS exporter
## derives every other required size from it.

const OUTPUT_PATH: String = "res://assets/icons/icon.png"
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
	quit(0)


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
