shader_type spatial;
render_mode diffuse_burley;
// The paint of a whole house. Every wall belongs to the room it looks into, so one material on all
// walls gives each room its own color, wallpaper, floor and skirting board.
//
// Rooms are boxes in the world. To add one, put it into all of the lists.

const int ROOMS = 15;
/** Lowest and highest corner of each room. */
const vec3 LOW[ROOMS] = {
	vec3(-7.0, 0.0, -6.0), vec3(-3.0, 0.0, -6.0), vec3(1.0, 0.0, -6.0),
	vec3(-7.0, 3.4, -6.0), vec3(-7.0, 3.4, -4.0), vec3(-3.0, 3.4, -4.0), vec3(1.0, 3.4, -4.0),
	vec3(-7.0, 6.8, -2.0), vec3(-7.0, 6.8, -6.0), vec3(-1.0, 6.8, -6.0), vec3(3.0, 6.8, -6.0),
	vec3(-15.0, 0.0, -6.0), vec3(-11.0, 0.0, -6.0), vec3(-11.0, 3.4, -6.0), vec3(-11.0, 6.8, -6.0)
};
const vec3 HIGH[ROOMS] = {
	vec3(-3.0, 3.2, 0.0), vec3(1.0, 3.2, 0.0), vec3(7.0, 3.2, 0.0),
	vec3(7.0, 6.6, -4.0), vec3(-3.0, 6.6, 0.0), vec3(1.0, 6.6, 0.0), vec3(7.0, 6.6, 0.0),
	vec3(7.0, 10.0, 0.0), vec3(-1.0, 10.0, -2.0), vec3(3.0, 10.0, -2.0), vec3(7.0, 10.0, -2.0),
	vec3(-11.0, 10.0, 2.0), vec3(-7.0, 3.2, 2.0), vec3(-7.0, 6.6, 2.0), vec3(-7.0, 10.0, 2.0)
};
const vec3 WHITE = vec3(0.71, 0.69, 0.64);
const vec3 PAINT[ROOMS] = {
	vec3(0.72, 0.66, 0.47), WHITE, vec3(0.55, 0.69, 0.59),
	WHITE, vec3(0.73, 0.55, 0.56), vec3(0.53, 0.62, 0.73), WHITE,
	WHITE, WHITE, WHITE, vec3(0.5, 0.61, 0.49),
	WHITE, WHITE, vec3(0.64, 0.57, 0.73), vec3(0.52, 0.69, 0.7)
};
/** 0 is plain. 1 has stripes with flowers, 2 diamonds and 3 leaves. */
const int PAPER[ROOMS] = { 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0 };
/** 0 is made of planks, 1 of tiles. */
const int FLOORING[ROOMS] = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1, 1, 0, 1 };
const vec3 PLASTER = vec3(0.33, 0.315, 0.29);
const float TEXEL = 40.0;  // Per metre.

varying vec3 place;
varying vec3 facing;

float random(vec2 seed) {
	return fract(sin(dot(seed, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec3 stripes(vec2 at, vec3 base) {
	float across = fract(at.x / 0.36);
	vec3 color = across < 0.5 ? base : base * vec3(0.9, 0.88, 0.8);
	if (abs(across - 0.5) < 0.035 || across < 0.035 || across > 0.965) {
		color = base * 0.72;
	}
	// A small flower in the middle of every other stripe.
	vec2 flower = vec2((across - 0.25) * 0.36, (fract(at.y / 0.42 + floor(at.x / 0.36) * 0.5) - 0.5) * 0.42);
	float ray = length(flower);
	float petals = 0.045 + 0.018 * cos(atan(flower.y, flower.x) * 5.0);
	if (ray < petals) {
		color = ray < 0.018 ? vec3(0.75, 0.5, 0.2) : vec3(0.68, 0.36, 0.33);
	} else if (abs(flower.x) < 0.01 && flower.y < 0.0 && flower.y > -0.12) {
		color = vec3(0.38, 0.47, 0.3);
	}
	return color;
}

vec3 diamonds(vec2 at, vec3 base) {
	vec2 cell = vec2(at.x + at.y * 0.6, at.x - at.y * 0.6) / 0.34;
	vec2 edge = abs(fract(cell) - 0.5);
	vec3 color = mod(floor(cell.x) + floor(cell.y), 2.0) < 0.5 ? base : base * vec3(1.08, 1.12, 1.1);
	if (max(edge.x, edge.y) > 0.46) {
		color = base * vec3(0.78, 0.66, 0.68);
	}
	if (max(edge.x, edge.y) < 0.08) {
		color = vec3(0.76, 0.66, 0.42);
	}
	return color;
}

vec3 leaves(vec2 at, vec3 base) {
	vec2 cell = vec2(at.x / 0.42, at.y / 0.5);
	cell.x += mod(floor(cell.y), 2.0) * 0.5;
	vec2 inner = (fract(cell) - 0.5) * vec2(0.42, 0.5);
	vec3 color = base;
	float side = abs(inner.x);
	// A pointed leaf, two smaller ones beside it, and a stem.
	float big = 0.075 * cos(clamp(inner.y * 9.0, -1.57, 1.57));
	float low = 0.05 * cos(clamp((inner.y + 0.11 - side * 0.5) * 16.0, -1.57, 1.57));
	if (side < big) {
		color = side < 0.012 ? base * 0.62 : base * 0.78;
	} else if (side < 0.075 + low && side > 0.06 && low > 0.004) {
		color = base * vec3(1.22, 1.17, 1.05);
	} else if (side < 0.01) {
		color = base * 0.7;
	}
	return color;
}

vec3 planks(vec2 at) {
	float board = floor(at.y / 0.2);
	float along = at.x + random(vec2(board, 3.0)) * 2.0;
	float piece = floor(along / 1.9);
	float tone = 0.8 + 0.35 * random(vec2(board, piece));
	float grain = 0.93 + 0.14 * random(vec2(floor(at.x * 6.0), floor(at.y * TEXEL)));
	bool is_gap = fract(at.y / 0.2) < 0.1 || fract(along / 1.9) < 0.012;
	return vec3(0.33, 0.23, 0.155) * tone * grain * (is_gap ? 0.45 : 1.0);
}

vec3 tiles(vec2 at) {
	vec2 cell = at / 0.4;
	vec2 edge = fract(cell);
	if (edge.x < 0.06 || edge.y < 0.06) {
		return vec3(0.27, 0.27, 0.25);
	}
	float tone = 0.92 + 0.12 * random(floor(cell));
	return (mod(floor(cell.x) + floor(cell.y), 2.0) < 0.5 ? vec3(0.53, 0.54, 0.5) : vec3(0.36, 0.4, 0.38)) * tone;
}

void fragment() {
	vec3 side = normalize(facing);
	vec3 inside = place + side * 0.12;
	int room = -1;
	for (int i = 0; i < ROOMS; i++) {
		if (all(greaterThan(inside, LOW[i])) && all(lessThan(inside, HIGH[i]))) {
			room = i;
			break;
		}
	}
	vec3 at = (floor(place * TEXEL) + 0.5) / TEXEL;
	vec2 wall = vec2(abs(side.x) > 0.5 ? at.z : at.x, at.y);
	vec3 color;
	if (room < 0) {
		color = PLASTER * (0.95 + 0.07 * random(floor(wall * vec2(1.6, 5.0))));
	} else if (side.y > 0.5 && place.y - LOW[room].y < 0.3) {
		color = FLOORING[room] == 0 ? planks(at.xz) : tiles(at.xz);
	} else if (side.y < -0.5) {
		color = WHITE * 0.95;
	} else {
		wall.y -= LOW[room].y;
		color = PAINT[room];
		if (PAPER[room] == 1) {
			color = stripes(wall, color);
		} else if (PAPER[room] == 2) {
			color = diamonds(wall, color);
		} else if (PAPER[room] == 3) {
			color = leaves(wall, color);
		}
		// Damp comes up from below, and the skirting board covers the worst of it.
		float damp = random(floor(wall * vec2(7.0, 9.0)));
		color *= 1.0 - 0.13 * smoothstep(1.0, 0.0, wall.y) - 0.05 * damp;
		if (wall.y < 0.13) {
			color = WHITE * (wall.y > 0.115 ? 0.55 : 0.82);
		}
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
