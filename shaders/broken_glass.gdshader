shader_type canvas_item;
render_mode unshaded;
// Bends the picture through the shards mapped out by broken_glass.gd and reddens the edges.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
/** How much red there is in the corners. */
uniform float red : hint_range(0.0, 1.0) = 0.0;
/** Darkens the corners instead. */
uniform bool hide_blood = false;
/** When dying, the map holds the falling pieces themselves and is shown as it is. */
uniform bool falling = false;
/** The furthest a shard shifts the picture, in big pixels. */
uniform float bend = 13.0;

void fragment() {
	vec4 piece = texture(TEXTURE, UV);
	if (falling) {
		COLOR = vec4(piece.rgb, 1.0);
	} else {
		// Shift by whole big pixels, to stay on the grid of the PS2 filter.
		vec2 shift = round((piece.rg - 0.5) * 2.0 * bend) * TEXTURE_PIXEL_SIZE;
		bool crack = piece.b > 0.9;
		bool shard = piece.a > 0.5 && !crack;
		vec3 color = textureLod(screen_texture, SCREEN_UV + (shard ? shift : vec2(0.0)), 0.0).rgb;
		if (shard) {
			color = color * (0.4 + piece.b) + vec3(0.03, 0.04, 0.045) * piece.b * piece.b;
		} else if (crack) {
			color = mix(color, vec3(0.8, 0.9, 0.95), piece.r * 0.85);
		}
		vec2 cell = (floor(UV / TEXTURE_PIXEL_SIZE) + 0.5) * TEXTURE_PIXEL_SIZE;
		float edge = smoothstep(0.45, 1.35, length(cell * 2.0 - 1.0));
		color = mix(color, hide_blood ? vec3(0.0) : vec3(0.5, 0.0, 0.0), floor(edge * red * 24.0) / 24.0);
		COLOR = vec4(color, 1.0);
	}
}
