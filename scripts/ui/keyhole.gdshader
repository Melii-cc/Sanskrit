shader_type canvas_item;
// Black screen with a keyhole-shaped gap in the middle.

void fragment() {
	vec2 screen = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = (SCREEN_UV - 0.5) * vec2(screen.x / screen.y, 1.0);

	float circle = length(p - vec2(0.0, -0.12)) - 0.2;
	float slot_width = mix(0.08, 0.17, smoothstep(0.0, 0.4, p.y));
	float slot = max(abs(p.x) - slot_width, max(-0.05 - p.y, p.y - 0.38));
	float hole = min(circle, slot);

	COLOR = vec4(0.0, 0.0, 0.0, smoothstep(-0.035, 0.0, hole));
}
