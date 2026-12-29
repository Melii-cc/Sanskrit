shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://shaders/color_vision.gdshaderinc"
// Retro post-processing on a full-screen quad: pixelation, posterization and gamma.
//
// It also hides the enemy's head behind a coarse mosaic, like a censored photograph.
//
// Setup: a MeshInstance3D with a 2x2 QuadMesh, Flip Faces on, and a large Extra Cull Margin.
// Its position doesn't matter, because vertex() pins it to the screen.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

/** Where the head is in the world, and its radius. Set by stalker.gd. No head if the radius is 0. */
global uniform vec4 censored_head;
/** Size of a block of the mosaic, as a share of the radius. */
uniform float censor_block : hint_range(0.1, 1.0) = 0.42;

/** Half the width of a big pixel, in screen pixels. 0 turns pixelation off. */
uniform float pixel_size : hint_range(0, 20, 1.0) = 2.0;
/** Number of brightness steps. 0 turns posterization off. */
uniform int levels : hint_range(0, 100) = 20;
/** x: power applied before posterizing. y: power applied after it. */
uniform vec2 gamma = vec2(0.45, 2.2);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float random(vec3 seed) {
	return fract(sin(dot(seed, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

// Replaces the color around the head by the average of a big block. dot_size is that of a big
// pixel, and like uv and everything else in here it is a share of the screen.
vec3 censor(vec3 color, vec2 uv, vec2 dot_size, mat4 view, mat4 projection, mat4 inverse_projection) {
	vec4 clip = projection * view * vec4(censored_head.xyz, 1.0);
	if (censored_head.w <= 0.0 || clip.w <= 0.05) {
		return color;
	}
	vec2 centre = floor((clip.xy / clip.w * 0.5 + 0.5) / dot_size) * dot_size;
	vec2 radius = censored_head.w * 0.5 / clip.w * abs(vec2(projection[0][0], projection[1][1]));
	// Whole big pixels, so that the blocks line up with the rest of the picture.
	float dots = max(round(radius.y * censor_block / dot_size.y), 2.0);
	vec2 block = dots * dot_size;
	vec2 cell = floor((uv + dot_size * 0.5 - centre) / block + 0.5);
	if (length(cell * block / (radius * vec2(0.95, 1.2))) > 1.0) {
		return color;
	}
	// Things in front of the head stay as they are.
	vec4 point = inverse_projection * vec4(uv * 2.0 - 1.0, textureLod(depth_texture, uv, 0.0).r, 1.0);
	if (-point.z / point.w < clip.w - censored_head.w) {
		return color;
	}
	// It never holds still.
	float time = floor(TIME * 11.0);
	vec2 slip = vec2(random(vec3(cell, time)), random(vec3(cell.yx, time + 7.0))) - 0.5;
	vec3 sum = vec3(0.0);
	for (int x = 0; x < 6; x++) {
		for (int y = 0; y < 6; y++) {
			vec2 at = (vec2(float(x), float(y)) + 0.5) / 6.0 - 0.5 + slip * 0.7;
			sum += min(textureLod(screen_texture, centre + (cell + at) * block, 0.0).rgb, vec3(1.0));
		}
	}
	return sum / 36.0 * mix(0.7, 1.35, random(vec3(cell, time + 3.0)));
}

void fragment() {
	// Pixelation. Doubling the size keeps the step divisions even.
	vec2 uv = SCREEN_UV;
	vec2 dot_size = 1.0 / vec2(textureSize(screen_texture, 0));
	if (pixel_size > 0.0) {
		vec2 screen_size = vec2(textureSize(screen_texture, 0));
		vec2 pixel_count = screen_size / (pixel_size * 2.0);
		uv = floor(SCREEN_UV * pixel_count) / pixel_count;
		dot_size = 1.0 / pixel_count;
	}
	// The built-in COLOR is read-only in spatial shaders, so a local variable stands in for it.
	vec3 color = textureLod(screen_texture, uv, 0.0).rgb;
	color = censor(color, uv, dot_size, VIEW_MATRIX, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
	color = help_vision(color);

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
