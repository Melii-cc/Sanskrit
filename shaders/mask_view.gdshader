shader_type canvas_item;
render_mode unshaded;

// What is left to see through the eye holes of a mask: two dim blurs in the dark that run into each
// other, with the nose in between. Everything is measured in heights of the screen.

global uniform float filter_pixel_size;

uniform float amount : hint_range(0.0, 1.0) = 0.0; // 0 without a mask, 1 with it right on the face.
uniform float aspect = 1.78;
uniform vec2 sway = vec2(0.0); // The holes lag behind the head.

const float EYE_APART = 0.27;
const vec2 EYE_SIZE = vec2(0.2, 0.17);

float blob(vec2 point, vec2 middle, vec2 size) {
	vec2 way = (point - middle) / size;
	return exp(-dot(way, way));
}

void fragment() {
	// In the same big pixels as the world behind it, which can be drawn in a smaller size (see settings.gd).
	float dot_size = max(filter_pixel_size * 2.0, 1.0);
	vec2 at = (floor(FRAGCOORD.xy / dot_size) + 0.5) * dot_size * SCREEN_PIXEL_SIZE;
	vec2 point = (at - 0.5) * vec2(aspect, 1.0) - sway;
	// Nothing about it is quite even, and it never quite holds still.
	point += 0.018 * vec2(sin(point.y * 11.0 + TIME * 0.7), sin(point.x * 9.0 - TIME * 0.5));
	float wide = mix(3.2, 1.0, amount);
	float seen = blob(point, vec2(-EYE_APART, 0.0), EYE_SIZE * wide) + blob(point, vec2(EYE_APART, 0.01), EYE_SIZE * wide);
	seen += 0.35 * blob(point, vec2(0.0, -0.02), vec2(0.2, 0.11) * wide);
	seen -= 0.7 * blob(point, vec2(0.0, 0.3), vec2(0.13, 0.19));
	float dark = 1.0 - smoothstep(0.12, 0.95, seen);
	COLOR = vec4(0.004, 0.003, 0.003, dark * smoothstep(0.0, 0.5, amount));
}
