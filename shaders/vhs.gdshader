shader_type canvas_item;
render_mode unshaded;
// Makes the main menu look like an old tape: colors that drift apart, grain, lines and dark corners.

#include "color_vision.gdshaderinc"

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
/** How far red and blue are apart, as a share of the width. */
uniform float split = 0.0011;
uniform float grain : hint_range(0.0, 1.0) = 0.13;
uniform float lines : hint_range(0.0, 1.0) = 0.1;
uniform float corners : hint_range(0.0, 1.0) = 0.55;
/** 1 tears the picture apart. The menu does that for a moment now and then. */
uniform float tear : hint_range(0.0, 1.0) = 0.0;

float random(vec2 at) {
	return fract(sin(dot(at, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float tick = floor(TIME * 24.0);
	float band = floor(uv.y * 26.0);
	uv.x += (random(vec2(band, tick)) - 0.5) * 0.05 * tear * step(0.55, random(vec2(tick, band * 3.1)));
	uv.x += sin(uv.y * 240.0 + TIME * 9.0) * 0.0002;
	float apart = split * (1.0 + 9.0 * tear) * (0.6 + 1.4 * abs(uv.x - 0.5));
	vec3 color = vec3(textureLod(screen_texture, uv + vec2(apart, 0.0), 0.0).r,
			textureLod(screen_texture, uv, 0.0).g, textureLod(screen_texture, uv - vec2(apart, 0.0), 0.0).b);
	// The grain is as coarse on a large screen as on a small one.
	vec2 speck = floor(uv * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0) * 540.0);
	color += (random(speck + mod(tick, 97.0) * 7.31) - 0.5) * grain * (0.35 + 0.65 * (1.0 - color.g));
	color *= 1.0 - lines * (0.5 + 0.5 * sin(uv.y * 540.0 * 3.14159));
	color *= 1.0 - corners * smoothstep(0.35, 0.95, length((uv - 0.5) * vec2(1.15, 1.0)) * 1.25);
	COLOR = vec4(help_vision(max(color, vec3(0.0))), 1.0);
}
