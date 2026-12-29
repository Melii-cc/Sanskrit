shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// The interface's half of ps2_filter.gdshader. The interface is drawn at one dot per big pixel
// (see hud.gd), so it is already pixelated and only the posterization and gamma are left to do.
// The values are copied from the world's filter when the game starts.

uniform int levels = 16;
uniform vec2 gamma = vec2(0.45, 2.2);

void fragment() {
	vec4 dot = texture(TEXTURE, UV);
	vec3 color = dot.a > 0.0 ? dot.rgb / dot.a : vec3(0.0);
	color = pow(color, vec3(gamma.x));
	float grayscale = max(color.r, max(color.g, color.b));
	if (levels > 0 && grayscale > 0.0) {
		float steps = float(levels);
		color *= round(grayscale * steps) / steps / grayscale;
	}
	COLOR = vec4(pow(color, vec3(gamma.y)) * dot.a, dot.a);
}
