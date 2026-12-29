// Moves the differences between colors that a color blind eye misses to where it can see them.

/** 0 off, 1 protanopia, 2 deuteranopia, 3 tritanopia, 4 achromatopsia. Set by settings.gd. */
global uniform int color_vision;

vec3 help_vision(vec3 color) {
	if (color_vision <= 0) {
		return color;
	}
	if (color_vision >= 4) {
		// Only brightness is left, so there is more of a difference between light and dark.
		float light = dot(color, vec3(0.299, 0.587, 0.114));
		return vec3(light * mix(0.7, 1.5, smoothstep(0.0, 0.35, light)));
	}
	// What is left of the color for that eye. The matrices are written column by column.
	mat3 seen = mat3(vec3(0.152286, 0.114503, -0.003882), vec3(1.052583, 0.786281, -0.048116),
			vec3(-0.204868, 0.099216, 1.051998));
	mat3 shift = mat3(vec3(0.0, 0.7, 0.7), vec3(0.0, 1.0, 0.0), vec3(0.0, 0.0, 1.0));
	if (color_vision == 2) {
		seen = mat3(vec3(0.367322, 0.280085, -0.01182), vec3(0.860646, 0.672501, 0.04294),
				vec3(-0.227968, 0.047413, 0.968881));
	} else if (color_vision == 3) {
		seen = mat3(vec3(1.255528, -0.078411, 0.004733), vec3(-0.076749, 0.930809, 0.691367),
				vec3(-0.178779, 0.147602, 0.3039));
		shift = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, 1.0, 0.0), vec3(0.7, 0.7, 0.0));
	}
	return max(color + shift * (color - seen * color), vec3(0.0));
}
