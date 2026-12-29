shader_type canvas_item;
render_mode unshaded;
// The game behind a menu: dark and out of focus.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
/** 0 shows the game as it is. */
uniform float amount : hint_range(0.0, 1.0) = 0.0;
/** How far the blur reaches, as a share of the screen's height. */
uniform float reach = 0.035;

void fragment() {
	vec2 step_size = vec2(SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y, 1.0) * reach * amount / 5.0;
	vec3 sum = vec3(0.0);
	float weights = 0.0;
	for (int x = -5; x <= 5; x++) {
		for (int y = -5; y <= 5; y++) {
			vec2 off = vec2(float(x), float(y));
			float weight = exp(-dot(off, off) * 0.09);
			sum += textureLod(screen_texture, SCREEN_UV + off * step_size, 0.0).rgb * weight;
			weights += weight;
		}
	}
	COLOR = vec4(sum / weights * mix(1.0, 0.36, amount), 1.0);
}
