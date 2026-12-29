shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Something lies there, but it cannot be made out: a few big blocks that never hold still, like a face
// that was blurred in a photograph.

uniform vec3 color : source_color = vec3(1.0, 0.85, 0.35);

float random(vec3 seed) {
	return fract(sin(dot(seed, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	// Always turned towards the camera.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 cell = floor(UV * 9.0);
	vec2 off = (cell + 0.5) / 9.0 - 0.5;
	float time = floor(TIME * 9.0);
	float shape = 1.0 - length(off * vec2(1.7, 2.6)) * 2.0;
	float tone = random(vec3(cell, time)) * 0.5 + random(vec3(cell, 4.0)) * 0.7;
	if (shape + tone * 0.35 < 0.22) {
		discard;
	}
	ALBEDO = mix(color * 0.35, mix(color, vec3(1.0), 0.5), tone * clamp(shape + 0.4, 0.0, 1.0)) * 0.9;
}
