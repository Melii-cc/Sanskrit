shader_type spatial;
render_mode cull_disabled;
// See-through surface made of a dot pattern, like old consoles did it. Real transparency is
// drawn after the PS2 filter grabs the screen, so it would vanish; this doesn't.

// Copied from the filter's pixel_size when the game starts (see player.gd).
global uniform float filter_pixel_size;

uniform vec3 color : source_color = vec3(0.65, 0.8, 0.85);
/** Every how many-th pixel is solid. */
uniform int spacing : hint_range(2, 6) = 3;

/** Below 1 draws it in front of walls. Set by viewmodel.gd for things held in the hand. */
uniform float z_clip : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	// Same grid as the filter, so that the dots line up with its big pixels.
	float pixel = max(1.0, filter_pixel_size * 2.0);
	ivec2 cell = ivec2(floor(FRAGCOORD.xy / pixel));
	if ((cell.x + cell.y * 2) % spacing != 0) {
		discard;
	}
	ALBEDO = color;
	ROUGHNESS = 0.15;
	SPECULAR = 0.7;
}
