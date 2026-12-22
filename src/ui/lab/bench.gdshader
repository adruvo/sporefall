shader_type canvas_item;
// The bench a dish stands on. Every dish has its own: oak by a window, a black grid under
// violet tubes, frosted steel, tread plate in lamp light, red cloth, and the tiles of the
// last lab with growth in every joint. Still, painted once, so it may cost a little.

uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;
uniform int style = 0;
uniform vec3 col_room : source_color = vec3(0.07, 0.25, 0.24);
uniform vec3 col_light : source_color = vec3(0.9, 0.85, 0.7);
uniform vec3 col_glow : source_color = vec3(0.12, 0.88, 0.69);
uniform vec2 area = vec2(1920.0, 1080.0);
uniform vec2 dish_at = vec2(960.0, 540.0);
uniform float dish_radius = 480.0;
uniform float glow = 0.0;
// How far the left side sinks into the dark, for a screen with text on it.
uniform float quiet = 0.0;

float noise(vec2 at) {
	return texture(grain_tex, at).r;
}

vec2 turn(vec2 v, float angle) {
	return vec2(v.x * cos(angle) - v.y * sin(angle), v.x * sin(angle) + v.y * cos(angle));
}

// Planks with long grain, knots and dark joints.
vec3 oak(vec2 at) {
	float board = floor(at.y / 178.0);
	float gap = abs(fract(at.y / 178.0) - 0.5) * 178.0;
	vec2 g = vec2(at.x / 1500.0 + board * 0.37, at.y / 150.0 + board * 0.61);
	float wave = noise(g * vec2(1.0, 0.7)) * 5.0;
	float ring = 0.5 + 0.5 * sin(wave * 9.0 + at.y * 0.05);
	float fine = noise(vec2(at.x / 700.0, at.y / 22.0 + board));
	vec3 col = col_room * (0.62 + 0.3 * ring + 0.55 * (fine - 0.5) + 0.12 * sin(board * 2.4));
	return col * (1.0 - 0.72 * smoothstep(84.0, 88.5, gap));
}

// A punched steel sheet, light catches the lower edge of every hole.
vec3 grid_plate(vec2 at) {
	vec2 cell = at / 34.0;
	cell.x += 0.5 * mod(floor(cell.y), 2.0);
	vec2 q = fract(cell) - 0.5;
	float hole = smoothstep(0.31, 0.26, length(q));
	float lip = smoothstep(0.07, 0.0, abs(length(q) - 0.32)) * clamp(q.y * 3.0, 0.0, 1.0);
	float brushed = noise(at / vec2(900.0, 40.0));
	vec3 col = col_room * (0.7 + 0.5 * (brushed - 0.5));
	col = mix(col, col_room * 0.1, hole);
	return col + col_light * lip * 0.22;
}

// Brushed steel that rime creeps over from the walls.
vec3 cold_steel(vec2 at, vec2 uv) {
	float brushed = noise(at / vec2(1300.0, 26.0));
	vec3 col = col_room * (0.72 + 0.75 * (brushed - 0.5));
	vec2 seam = abs(fract((at - dish_at) / vec2(640.0, 900.0) + 0.5) - 0.5) * vec2(640.0, 900.0);
	col *= 1.0 - 0.5 * smoothstep(3.0, 0.0, min(seam.x, seam.y));
	float wall = length((uv - 0.5) * vec2(1.0, 0.95));
	float fern = abs(noise(at / 230.0) - 0.5) + 0.6 * abs(noise(at / 90.0 + 0.4) - 0.5);
	float rime = smoothstep(0.32, 0.66, wall + 0.35 * (noise(at / 380.0) - 0.5));
	float needle = smoothstep(0.16, 0.0, fern) * rime;
	col = mix(col, col_light * 0.34, rime * 0.4);
	return col + col_light * needle * 0.26;
}

// Tread plate with raised lozenges, oily and warm.
vec3 tread(vec2 at) {
	vec2 cell = at / 62.0;
	float odd = mod(floor(cell.x) + floor(cell.y), 2.0);
	vec2 q = turn(fract(cell) - 0.5, odd < 0.5 ? 0.785 : -0.785);
	float body = length(q * vec2(1.0, 3.6));
	float bump = smoothstep(0.42, 0.34, body);
	float lit = smoothstep(0.42, 0.3, length((q + vec2(0.02, 0.018)) * vec2(1.0, 3.6)));
	float stain = noise(at / 520.0);
	vec3 col = col_room * (0.42 + 0.5 * stain + 0.3 * (noise(at / 60.0) - 0.5));
	col = mix(col, col_room * (0.9 + 0.4 * stain), bump);
	return col + col_light * (lit - bump) * bump * 0.4 + col_light * bump * 0.05;
}

// A surgical cloth in folds.
vec3 cloth(vec2 at) {
	// Long soft waves, bent by a slow noise so no two folds are alike.
	vec2 q = turn(at, 0.42) / 620.0;
	float bend = noise(q * 0.09) * 5.0 + noise(q * vec2(0.05, 0.2) + 0.4) * 2.0;
	float phase = q.x * 5.2 + bend + 0.6 * sin(q.y * 1.7);
	float folds = 0.5 + 0.5 * sin(phase);
	float slope = cos(phase) * (0.55 + 0.45 * sin(phase * 0.37 + q.y * 2.0));
	float weave = 0.5 + 0.25 * sin(at.x * 1.6) * sin(at.y * 1.6);
	vec3 col = col_room * (0.5 + 0.26 * slope + 0.22 * folds);
	return col * (0.86 + 0.2 * weave);
}

// Cracked tiles; the joints are alive.
vec3 tiles(vec2 at) {
	vec2 cell = at / 148.0 + vec2(0.23, 0.1);
	vec2 id = floor(cell);
	vec2 q = abs(fract(cell) - 0.5);
	float joint = smoothstep(0.468, 0.485, max(q.x, q.y));
	float tone = fract(sin(dot(id, vec2(12.9, 78.2))) * 43758.5);
	float crack = smoothstep(0.018, 0.0, abs(noise(at / 330.0 + tone * 0.02) - 0.5)) * step(0.45, tone);
	vec3 col = col_room * (0.62 + 0.26 * tone + 0.3 * (noise(at / 210.0) - 0.5));
	col *= 1.0 - 0.6 * crack;
	float moss = noise(at / 410.0 + 0.2) + 0.45 * (noise(at / 70.0) - 0.5);
	float far = length((at - dish_at) / dish_radius);
	float grown = smoothstep(0.5, 0.68, moss + 0.12 * far);
	col = mix(col, col_room * 0.12, joint);
	col = mix(col, col_glow * vec3(0.16, 0.24, 0.14) * (0.5 + noise(at / 26.0)), grown * 0.85);
	float hair = smoothstep(0.03, 0.0, abs(noise(at / 160.0 + 0.6) - 0.5)) * smoothstep(0.42, 0.6, moss);
	return col + col_glow * (joint * 0.16 * smoothstep(0.4, 0.55, moss) + hair * 0.2);
}

// Light through a window with crossbars.
float window_light(vec2 p) {
	vec2 q = turn(p - vec2(-1.15, -0.2), -0.5);
	q.x += q.y * 0.35;
	float pane = smoothstep(0.62, 0.56, abs(q.x)) * smoothstep(1.25, 1.1, abs(q.y));
	pane *= smoothstep(0.02, 0.05, abs(q.x)) * smoothstep(0.02, 0.05, abs(abs(q.y) - 0.42));
	vec2 s = turn(p - vec2(1.35, 0.2), -0.5);
	s.x += s.y * 0.35;
	float side = smoothstep(0.42, 0.34, abs(s.x)) * smoothstep(1.2, 1.0, abs(s.y));
	side *= smoothstep(0.02, 0.06, abs(abs(s.y) - 0.4));
	return pane + side * 0.6;
}

void fragment() {
	vec2 at = UV * area;
	vec2 p = (at - dish_at) / dish_radius;
	float r = length(p);
	vec2 lamp = p - vec2(-0.45, -0.55);
	float pool = exp(-dot(lamp, lamp) * 0.4);
	vec3 col;
	vec3 light = vec3(0.34) + vec3(0.8) * pool;
	if (style == 0) {
		col = oak(at);
		light = vec3(0.34) + col_light * (0.3 * pool + 0.85 * window_light(p));
	} else if (style == 1) {
		col = grid_plate(at);
		float tubes = exp(-abs(abs(p.x) - 1.16) * 4.0) * smoothstep(1.25, 0.2, abs(p.y - 0.1));
		light = vec3(0.24) + col_light * (0.25 * pool + 1.5 * tubes);
	} else if (style == 2) {
		col = cold_steel(at, UV);
		light = vec3(0.5) + col_light * 0.62 * exp(-dot(p - vec2(0.9, -1.1), p - vec2(0.9, -1.1)) * 0.3);
	} else if (style == 3) {
		col = tread(at);
		float left = exp(-dot(p - vec2(-1.5, 0.6), p - vec2(-1.5, 0.6)) * 0.8);
		float right = exp(-dot(p - vec2(1.6, -0.3), p - vec2(1.6, -0.3)) * 0.8);
		light = vec3(0.22) + col_light * (0.3 * pool + 0.95 * left + 0.7 * right);
	} else if (style == 4) {
		col = cloth(at);
		light = vec3(0.22) + col_light * 1.05 * exp(-r * r * 0.36);
	} else {
		col = tiles(at);
		float torch = exp(-dot(p - vec2(1.3, 0.7), p - vec2(1.3, 0.7)) * 0.9);
		light = vec3(0.3) + col_light * (0.5 * pool + 0.7 * torch);
	}
	col *= light;
	// The colony lights up the bench around the glass.
	float spill = exp(-max(r - 1.0, 0.0) * 3.2);
	col += col_glow * spill * (0.03 + 0.2 * glow) * (0.5 + col / max(col_room, vec3(0.05)));
	// Contact shadow, away from the lamp.
	float under = smoothstep(1.24, 0.97, length(p - vec2(0.05, 0.075)));
	col *= 1.0 - 0.78 * under;
	vec2 edge = UV - 0.5;
	col *= 1.0 - 0.5 * smoothstep(0.42, 0.82, length(edge * vec2(1.0, 0.9)));
	col *= 1.0 - 0.72 * quiet * smoothstep(0.52, 0.2, UV.x);
	COLOR = vec4(col, 1.0);
}
