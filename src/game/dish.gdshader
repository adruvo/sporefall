shader_type canvas_item;
// Draws one petri dish from the two state textures of DishGrid. The grid is 192 cells
// wide; blur taps, a noise warp and thresholds turn the cells into organic glowing hyphae.

uniform sampler2D state_a : filter_linear, repeat_disable;
uniform sampler2D state_b : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float time = 0.0;
// Current sim time in the unit of the birth channel (0..1).
uniform float birth_now = 0.0;
uniform vec3 col_myc : source_color = vec3(0.1, 0.85, 0.65);
uniform vec3 col_hot : source_color = vec3(0.85, 1.0, 0.9);
uniform vec3 col_rival : source_color = vec3(1.0, 0.2, 0.6);
uniform vec3 col_anti : source_color = vec3(0.6, 0.85, 1.0);
uniform vec3 col_symbiont : source_color = vec3(0.65, 0.45, 1.0);
uniform vec3 col_agar : source_color = vec3(0.03, 0.09, 0.09);
uniform vec3 col_lamp : source_color = vec3(0.55, 0.3, 1.0);
uniform float lamp_angle = 0.0;
uniform float lamp_width = 0.0;
uniform float takeover = 0.0;
uniform float motion = 1.0;
uniform float dim = 0.0;

const float TEXEL = 1.0 / 192.0;
const float DISH_R = 0.948;

vec2 blur_near(vec2 uv) {
	vec2 sum = texture(state_a, uv).rg * 0.28;
	sum += texture(state_a, uv + vec2(TEXEL, 0.0)).rg * 0.11;
	sum += texture(state_a, uv - vec2(TEXEL, 0.0)).rg * 0.11;
	sum += texture(state_a, uv + vec2(0.0, TEXEL)).rg * 0.11;
	sum += texture(state_a, uv - vec2(0.0, TEXEL)).rg * 0.11;
	sum += texture(state_a, uv + vec2(TEXEL, TEXEL)).rg * 0.07;
	sum += texture(state_a, uv - vec2(TEXEL, TEXEL)).rg * 0.07;
	sum += texture(state_a, uv + vec2(TEXEL, -TEXEL)).rg * 0.07;
	sum += texture(state_a, uv - vec2(TEXEL, -TEXEL)).rg * 0.07;
	return sum;
}

vec2 halo(vec2 uv) {
	vec2 sum = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.7854;
		vec2 dir = vec2(cos(angle), sin(angle));
		sum += texture(state_a, uv + dir * TEXEL * 3.5).rg * 0.075;
		sum += texture(state_a, uv + dir.yx * vec2(1.0, -1.0) * TEXEL * 7.5).rg * 0.05;
	}
	return sum;
}

void fragment() {
	// The quad is 6 percent larger than the grid so the drop shadow has room.
	vec2 p = (UV - 0.5) * 2.12;
	vec2 guv = p * 0.5 + 0.5;
	float r = length(p);
	float t = time * motion;
	vec3 noise_a = texture(noise_tex, guv * 2.3 + vec2(t * 0.006, 0.0)).rgb;
	vec3 noise_b = texture(noise_tex, guv * 9.0 + vec2(0.37, 0.11)).rgb;
	vec2 warp = (vec2(noise_a.r, noise_b.g) - 0.5) * TEXEL * 2.4;
	vec2 uv = guv + warp;

	vec2 near = blur_near(uv);
	vec2 glow = halo(uv);
	vec4 info = texture(state_b, uv);
	// The depth channel jumps between neighbor cells; average it so pulses stay soft.
	float depth = info.r * 0.4;
	depth += texture(state_b, uv + vec2(TEXEL * 1.5, 0.0)).r * 0.15;
	depth += texture(state_b, uv - vec2(TEXEL * 1.5, 0.0)).r * 0.15;
	depth += texture(state_b, uv + vec2(0.0, TEXEL * 1.5)).r * 0.15;
	depth += texture(state_b, uv - vec2(0.0, TEXEL * 1.5)).r * 0.15;
	float anti = texture(state_a, uv).b;

	// Agar: dark gel, a little lighter in the middle, with a faint grain.
	vec3 col = col_agar * (1.25 - r * 0.55);
	col += (noise_b.b - 0.5) * 0.012;
	col += col_agar * 0.6 * smoothstep(0.55, 0.0, length(p - vec2(-0.25, -0.3)));

	// Lamp wedge of the UV dishes.
	if (lamp_width > 0.0) {
		float ang = atan(p.y, p.x);
		float diff = abs(mod(ang - lamp_angle + PI, TAU) - PI);
		float beam = smoothstep(lamp_width * 0.5, lamp_width * 0.5 - 0.12, diff);
		beam *= 0.75 + 0.25 * sin(r * 40.0 - t * 6.0);
		col += col_lamp * beam * 0.34 * smoothstep(0.02, 0.2, r);
		float lamp_edge = smoothstep(0.05, 0.0, abs(diff - lamp_width * 0.5));
		col += col_lamp * lamp_edge * 0.5;
	}

	// Antibiotic disc: pale haze with a dotted ring pattern.
	float anti_mask = smoothstep(0.15, 0.7, anti);
	float dots = smoothstep(0.55, 0.75, noise_b.r) * 0.5;
	float rings = 0.5 + 0.5 * sin(anti * 9.0 + noise_a.b * 6.0);
	col = mix(col, col_anti * (0.2 + dots * 0.22 + rings * 0.08), anti_mask * 0.8);
	float anti_edge = anti_mask * (1.0 - smoothstep(0.55, 1.0, anti));
	col += col_anti * anti_edge * 0.8;

	// Soft glow around everything alive.
	col += col_myc * glow.r * 0.42;
	col += col_rival * glow.g * 0.3;

	// Mycelium body.
	float body = smoothstep(0.16, 0.5, near.r);
	float core = smoothstep(0.45, 0.9, near.r);
	float age = clamp((birth_now - info.g) * 255.0 / 14.0, 0.0, 1.0);
	float wave = sin(depth * 255.0 * 0.16 - t * 4.5);
	float pulse = pow(0.5 + 0.5 * wave, 3.0);
	float fiber = 0.72 + 0.56 * noise_b.b;
	vec3 myc = mix(col_hot, col_myc, smoothstep(0.0, 1.0, age));
	myc = mix(myc, col_symbiont, info.b * 0.45);
	float veins = smoothstep(0.42, 0.62, noise_a.r) * 0.16;
	float bright = (0.46 + veins + 0.8 * (1.0 - age)) * fiber;
	bright += pulse * (0.22 + 0.3 * core);
	bright *= 0.55 + 0.45 * core;
	col = mix(col, myc * bright, body);
	col += col_hot * pulse * core * 0.06;

	// Rival bacteria: wet, blobby, slowly breathing.
	float wobble = 0.06 * sin(t * 2.0 + noise_a.g * 12.0);
	float rival = smoothstep(0.2 + wobble, 0.55 + wobble, near.g);
	float rival_core = smoothstep(0.6, 1.0, near.g);
	vec3 rival_col = col_rival * (0.45 + 0.4 * rival_core + 0.35 * noise_b.g);
	col = mix(col, rival_col, rival);
	col += col_rival * rival * (1.0 - rival_core) * 0.25;

	// Takeover: a wave of light runs from the middle to the rim and leaves it all alive.
	if (takeover > 0.0) {
		float front = takeover * 1.25;
		float filled = smoothstep(front, front - 0.25, r);
		float edge = smoothstep(0.14, 0.0, abs(r - front + 0.05));
		vec3 alive = col_myc * (0.75 + 0.5 * noise_b.b + 0.4 * pulse);
		col = mix(col, alive, filled * 0.9);
		col += col_hot * edge * 1.2;
	}

	// Glass: shadow under the rim, the rim itself, two reflections.
	float inside = smoothstep(DISH_R + 0.004, DISH_R - 0.004, r);
	col *= 1.0 - 0.55 * smoothstep(DISH_R - 0.1, DISH_R, r);
	float rim = smoothstep(DISH_R - 0.006, DISH_R + 0.006, r) * smoothstep(1.0, 0.985, r);
	float rim_light = 0.5 + 0.5 * dot(normalize(p + vec2(0.0001)), normalize(vec2(-0.6, -0.8)));
	vec3 rim_col = mix(vec3(0.05, 0.12, 0.13), vec3(0.55, 0.85, 0.85), pow(rim_light, 5.0));
	rim_col += vec3(0.2, 0.35, 0.35) * pow(1.0 - rim_light, 8.0);
	rim_col *= 0.7 + 0.3 * smoothstep(DISH_R, DISH_R + 0.02, r);
	vec3 out_col = mix(rim_col, col, inside);
	float shine_ang = atan(p.y, p.x);
	float shine = smoothstep(0.035, 0.0, abs(r - 0.86)) * smoothstep(0.5, 0.0, abs(shine_ang + 2.2));
	shine += smoothstep(0.02, 0.0, abs(r - 0.8)) * smoothstep(0.22, 0.0, abs(shine_ang - 0.95)) * 0.6;
	out_col += vec3(0.6, 0.9, 0.9) * shine * 0.1 * inside;
	out_col *= 1.0 - dim * 0.6;

	float alpha = max(inside, rim);
	// Soft drop shadow of the dish on the bench.
	float shadow = smoothstep(1.06, 0.98, length(p - vec2(0.012, 0.02))) * 0.55;
	float coverage = max(alpha, shadow * (1.0 - alpha));
	COLOR = vec4(out_col * (alpha / max(coverage, 0.001)), coverage);
}
