// Digital rain backdrop (brief 9.1): columns of blocky glyphs falling behind the panels, very
// low contrast. Procedural (no nodes, no textures): each cell is a random 3x5 bit pattern lit
// by a fading trail under each column's moving head.
shader_type canvas_item;

uniform vec4 glyph_color : source_color = vec4(0.22, 1.0, 0.42, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.14;
uniform float columns = 26.0;
// Cell height as a multiple of its width.
uniform float cell_aspect = 1.4;
uniform float trail_rows = 14.0;
uniform float animate = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float t = TIME * animate;
	float rows = columns * (SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y) / cell_aspect;
	vec2 grid = vec2(SCREEN_UV.x * columns, SCREEN_UV.y * rows);
	vec2 cell = floor(grid);
	vec2 inside = fract(grid);
	float speed = 1.5 + 5.0 * hash(vec2(cell.x, 1.0));
	float head = mod(t * speed + hash(vec2(cell.x, 2.0)) * 300.0, rows + trail_rows * 2.0);
	float behind = head - cell.y;
	float trail = step(0.0, behind) * (1.0 - clamp(behind / trail_rows, 0.0, 1.0));
	float change = floor(t * (0.5 + hash(cell) * 2.0));
	vec2 bit = floor(inside * vec2(3.0, 5.0));
	float lit = step(0.45, hash(cell * vec2(13.0, 7.0) + bit + change * 17.0));
	float margin = step(0.12, inside.x) * step(inside.x, 0.88) * step(0.08, inside.y);
	margin *= step(inside.y, 0.92);
	COLOR = vec4(glyph_color.rgb, glyph_color.a * strength * trail * lit * margin);
}
