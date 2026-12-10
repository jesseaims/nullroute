// CRT overlay (brief 9.1): reads the screen and adds scanlines, a slight barrel curvature,
// vignette, chromatic aberration, a slow flicker, light noise and the glitch flash.
// Every part scales with `intensity` and has its own on/off uniform (1.0 or 0.0).
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float intensity : hint_range(0.0, 1.0) = 0.5;
uniform float scanlines = 1.0;
uniform float curvature = 1.0;
uniform float chromatic = 1.0;
uniform float flicker = 1.0;
// Glitch flash strength, animated from 1 to 0 by the script.
uniform float glitch : hint_range(0.0, 1.0) = 0.0;
// 0.0 freezes the time-based parts (Battery Saver).
uniform float animate = 1.0;
// One dark row every `scanline_period` physical pixels.
uniform float scanline_period = 3.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

vec2 barrel(vec2 uv, float amount) {
	vec2 centered = uv * 2.0 - 1.0;
	centered += centered * (centered.yx * centered.yx) * amount;
	return centered * 0.5 + 0.5;
}

void fragment() {
	float t = TIME * animate;
	vec2 uv = barrel(SCREEN_UV, 0.04 * intensity * curvature);
	if (glitch > 0.0) {
		float band = floor(uv.y * 28.0) + floor(t * 24.0);
		float r = hash(vec2(band, 3.7));
		uv.x += (r - 0.5) * 0.08 * glitch * step(0.55, r);
	}
	float split = 0.0022 * intensity * chromatic + 0.008 * glitch;
	vec3 color = vec3(
		texture(screen_tex, uv + vec2(split, 0.0)).r,
		texture(screen_tex, uv).g,
		texture(screen_tex, uv - vec2(split, 0.0)).b
	);
	float row = step(mod(FRAGCOORD.y, scanline_period), 1.0);
	color *= 1.0 - 0.3 * intensity * scanlines * row;
	vec2 from_center = uv - 0.5;
	color *= 1.0 - dot(from_center, from_center) * 0.9 * intensity;
	color *= 1.0 - 0.035 * intensity * flicker * (0.5 + 0.5 * sin(t * 6.0));
	color += (hash(FRAGCOORD.xy + fract(t) * 91.0) - 0.5) * 0.04 * intensity;
	vec2 inside = step(vec2(0.0), uv) * step(uv, vec2(1.0));
	COLOR = vec4(color * inside.x * inside.y, 1.0);
}
