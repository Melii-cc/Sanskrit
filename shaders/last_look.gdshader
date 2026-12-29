shader_type canvas_item;
// The end: everything turns red, with a vignette that closes in and throbs. In big pixels.

uniform float red : hint_range(0.0, 1.0) = 0.0;
uniform float black : hint_range(0.0, 1.0) = 0.0;
uniform vec2 dots = vec2(320.0, 180.0);
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
	vec2 at = (floor(SCREEN_UV * dots) + 0.5) / dots;
	vec3 color = textureLod(screen, at, 0.0).rgb;
	float bright = dot(color, vec3(0.35, 0.5, 0.15));
	vec3 bloody = vec3(bright * 1.9 + 0.1, bright * 0.28, bright * 0.22);
	color = mix(color, bloody, red);
	vec2 off = (at - 0.5) * vec2(1.05, 1.15);
	float edge = smoothstep(0.24, 0.66, length(off) + sin(TIME * 5.0) * 0.015);
	edge = floor(edge * 9.0) / 9.0;
	color = mix(color, vec3(0.34, 0.0, 0.01), edge * red);
	COLOR = vec4(color * (1.0 - black), 1.0);
}
