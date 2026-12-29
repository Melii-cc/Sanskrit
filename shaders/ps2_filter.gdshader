shader_type spatial;
render_mode unshaded, fog_disabled;
// Retro post-processing on a full-screen quad: pixelation, posterization and gamma.
//
// Setup: a MeshInstance3D with a 2x2 QuadMesh, Flip Faces on, and a large Extra Cull Margin.
// Its position doesn't matter, because vertex() pins it to the screen.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable;

/** Half the width of a big pixel, in screen pixels. 0 turns pixelation off. */
uniform float pixel_size : hint_range(0, 20, 1.0) = 2.0;
/** Number of brightness steps. 0 turns posterization off. */
uniform int levels : hint_range(0, 100) = 20;
/** x: power applied before posterizing. y: power applied after it. */
uniform vec2 gamma = vec2(0.45, 2.2);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	// Pixelation. Doubling the size keeps the step divisions even.
	vec2 uv = SCREEN_UV;
	if (pixel_size > 0.0) {
		vec2 screen_size = vec2(textureSize(screen_texture, 0));
		vec2 pixel_count = screen_size / (pixel_size * 2.0);
		uv = floor(SCREEN_UV * pixel_count) / pixel_count;
	}
	// The built-in COLOR is read-only in spatial shaders, so a local variable stands in for it.
	vec3 color = textureLod(screen_texture, uv, 0.0).rgb;

	color = pow(max(color, vec3(0.0)), vec3(gamma.x));

	// Posterization: move the brightness to its nearest level and keep the hue.
	float grayscale = max(color.r, max(color.g, color.b));
	if (levels > 0 && grayscale > 0.0) {
		float steps = float(levels);
		float lower = floor(grayscale * steps) / steps;
		float upper = ceil(grayscale * steps) / steps;
		float level = abs(grayscale - lower) <= abs(upper - grayscale) ? lower : upper;
		color *= level / grayscale;
	}

	ALBEDO = pow(color, vec3(gamma.y));
}
