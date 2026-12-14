shader_type canvas_item;
// Draws one petri dish from the two state textures of DishGrid. The grid is only 192 cells
// wide. A cubic B-spline filter turns it into smooth fields, streaks along the growth
// direction give it hyphae, and the vein channel draws the branching trunks that carry the
// colony. Channels of state_b are zero where there is no mycelium, so dividing a filtered
// channel by the filtered mycelium gives a clean value right up to the edge.

uniform sampler2D state_a : filter_linear, repeat_disable;
uniform sampler2D state_b : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D fiber_tex : filter_linear_mipmap, repeat_enable;
uniform float time = 0.0;
// How far the pulse has travelled along the veins. Kept by the view so a surge can speed
// it up without a jump.
uniform float pulse_phase = 0.0;
// Current sim time in the unit of the birth channel (0..1).
uniform float birth_now = 0.0;
uniform vec3 col_myc : source_color = vec3(0.1, 0.85, 0.65);
uniform vec3 col_hot : source_color = vec3(0.85, 1.0, 0.9);
uniform vec3 col_deep : source_color = vec3(0.02, 0.2, 0.24);
uniform vec3 col_sap : source_color = vec3(1.0, 0.8, 0.4);
uniform vec3 col_rival : source_color = vec3(1.0, 0.2, 0.6);
uniform vec3 col_anti : source_color = vec3(0.6, 0.85, 1.0);
uniform vec3 col_symbiont : source_color = vec3(0.65, 0.45, 1.0);
uniform vec3 col_agar : source_color = vec3(0.03, 0.09, 0.09);
uniform vec3 col_lamp : source_color = vec3(0.55, 0.3, 1.0);
uniform vec3 col_rim : source_color = vec3(0.55, 0.85, 0.85);
uniform float lamp_angle = 0.0;
uniform float lamp_width = 0.0;
uniform int lamp_count = 1;
// Plate shadows: angle, start distance (0..1 of the dish), half width.
uniform vec3 shadows[4];
uniform int shadow_count = 0;
uniform float surge = 0.0;
uniform float takeover = 0.0;
uniform float motion = 1.0;
uniform float dim = 0.0;

const float SIZE = 192.0;
const float TEXEL = 1.0 / 192.0;
const float DISH_R = 0.948;

// Cubic B-spline filter in four bilinear taps. Smooth to the second derivative, so cell
// steps never show as stairs.
vec4 smooth_cells(sampler2D tex, vec2 uv) {
	vec2 at = uv * SIZE - 0.5;
	vec2 f = fract(at);
	vec2 base = at - f;
	vec2 f2 = f * f;
	vec2 f3 = f2 * f;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec2 g1 = 1.0 - w0 - w1;
	vec2 low = (base - 0.5 + w1 / (w0 + w1)) * TEXEL;
	vec2 high = (base + 1.5 + w3 / g1) * TEXEL;
	vec4 top = mix(texture(tex, vec2(low.x, low.y)), texture(tex, vec2(high.x, low.y)), g1.x);
	vec4 bottom = mix(texture(tex, vec2(low.x, high.y)), texture(tex, vec2(high.x, high.y)), g1.x);
	return mix(top, bottom, g1.y);
}

void fragment() {
	// The quad is 6 percent larger than the grid so the drop shadow has room.
	vec2 p = (UV - 0.5) * 2.12;
	vec2 guv = p * 0.5 + 0.5;
	float r = length(p);
	float t = time * motion;
	vec3 noise_a = texture(noise_tex, guv * 2.3 + vec2(t * 0.006, 0.0)).rgb;
	float noise_b = texture(noise_tex, guv * 7.0 + vec2(0.37, 0.11)).r;
	float noise_c = texture(noise_tex, guv * 7.0 + vec2(0.81, 0.53)).r;
	// A slow warp bends every line a little, so nothing follows the grid.
	vec2 uv = guv + (vec2(noise_b, noise_c) - 0.5) * TEXEL * 1.5;

	vec4 a = smooth_cells(state_a, uv);
	vec4 b = smooth_cells(state_b, uv);
	vec2 ox = vec2(TEXEL * 1.1, 0.0);
	vec2 oy = vec2(0.0, TEXEL * 1.1);
	vec2 ax = smooth_cells(state_a, uv + ox).rg;
	vec2 ay = smooth_cells(state_a, uv + oy).rg;
	vec4 bx = smooth_cells(state_b, uv + ox);
	vec4 by = smooth_cells(state_b, uv + oy);

	// Wide rings: light around everything alive, thickness of the mat, glow of the veins.
	vec2 halo = vec2(0.0);
	float vein_glow = 0.0;
	for (int i = 0; i < 8; i++) {
		float turn = float(i) * 0.7854 + 0.2;
		vec2 dir = vec2(cos(turn), sin(turn)) * TEXEL;
		halo += texture(state_a, uv + dir * 3.5).rg * 0.075;
		halo += texture(state_a, uv + dir.yx * 8.0).rg * 0.05;
		vein_glow += texture(state_b, uv + dir * 2.2).a * 0.125;
	}

	float solid = max(a.r, 0.04);
	float depth = b.r / solid;
	float birth = b.g / solid;
	float symbiont = b.b / solid;
	float vein = b.a;

	// Hyphae: fine noise smeared along the direction of growth, taken over a wide step so
	// single cells do not bend it.
	vec2 wx = vec2(TEXEL * 3.0, 0.0);
	vec2 wy = vec2(0.0, TEXEL * 3.0);
	vec4 around = vec4(
		texture(state_b, uv + wx).r / max(texture(state_a, uv + wx).r, 0.04),
		texture(state_b, uv - wx).r / max(texture(state_a, uv - wx).r, 0.04),
		texture(state_b, uv + wy).r / max(texture(state_a, uv + wy).r, 0.04),
		texture(state_b, uv - wy).r / max(texture(state_a, uv - wy).r, 0.04)
	);
	vec2 along = normalize(vec2(around.x - around.y, around.z - around.w) + vec2(0.00001));
	float fiber = 0.0;
	for (int i = -4; i <= 4; i++) {
		fiber += texture(fiber_tex, (uv + along * TEXEL * float(i) * 1.2) * 5.0).r;
	}
	fiber = clamp((fiber / 9.0 - 0.5) * 3.6 + 0.5, 0.0, 1.0);

	// Agar: dark gel, a little lighter in the middle, with a faint grain.
	vec3 col = col_agar * (1.25 - r * 0.55);
	col += (noise_b - 0.5) * 0.012;
	col += col_agar * 0.6 * smoothstep(0.55, 0.0, length(p - vec2(-0.25, -0.3)));

	// Lamp wedges with the shadows of the plates cut out.
	float beam = 0.0;
	float lamp_edge = 0.0;
	if (lamp_width > 0.0) {
		float ang = atan(p.y, p.x);
		float shade = 0.0;
		for (int i = 0; i < shadow_count; i++) {
			float off = abs(mod(ang - shadows[i].x + PI, TAU) - PI);
			float covered = smoothstep(shadows[i].z + 0.015, shadows[i].z - 0.015, off);
			shade = max(shade, covered * smoothstep(shadows[i].y - 0.01, shadows[i].y + 0.03, r));
		}
		for (int i = 0; i < lamp_count; i++) {
			float center = lamp_angle + TAU * float(i) / float(lamp_count);
			float diff = abs(mod(ang - center + PI, TAU) - PI);
			beam = max(beam, smoothstep(lamp_width * 0.5, lamp_width * 0.5 - 0.1, diff));
			lamp_edge = max(lamp_edge, smoothstep(0.035, 0.0, abs(diff - lamp_width * 0.5)));
		}
		float lit = (1.0 - shade) * smoothstep(0.02, 0.2, r);
		beam *= lit;
		lamp_edge *= lit * (1.0 - takeover);
		float ripple = 0.8 + 0.2 * sin(r * 40.0 - t * 6.0);
		col += col_lamp * (beam * ripple * 0.3 + lamp_edge * 0.4);
		// Shadows stay readable when the lamp is elsewhere: a cool, quiet wedge.
		col = mix(col, col * vec3(0.4, 0.5, 0.62), shade * 0.75);
	}

	// Antibiotic disc: pale haze with a dotted ring pattern.
	float anti_mask = smoothstep(0.15, 0.7, a.b);
	float dots = smoothstep(0.55, 0.75, noise_b) * 0.5;
	float rings = 0.5 + 0.5 * sin(a.b * 9.0 + noise_a.b * 6.0);
	col = mix(col, col_anti * (0.2 + dots * 0.22 + rings * 0.08), anti_mask * 0.8);
	col += col_anti * anti_mask * (1.0 - smoothstep(0.55, 1.0, a.b)) * 0.5;

	// The colony lies on the gel: a soft shadow beside it, then its own light around it.
	float cast = texture(state_a, guv - vec2(0.9, 1.4) * TEXEL * 1.6).r;
	col *= 1.0 - 0.5 * cast;
	col += col_myc * halo.r * 0.2;
	col += col_rival * halo.g * 0.3;

	// Mycelium body. The streaks move the threshold, so the edge ends in fine hairs.
	float body = smoothstep(0.3, 0.52, a.r + (fiber - 0.5) * 0.2 * (1.0 - a.r * 0.7));
	float seconds = max(birth_now - birth, 0.0) * 51.0;
	float fresh = exp(-seconds * 1.1) * (1.0 - takeover);
	float young = exp(-seconds * 0.22);
	float thick = smoothstep(0.35, 1.0, halo.r);
	// Old growth sinks into a deep tone, bands of it drift with the distance from the origin.
	float band = 0.5 + 0.5 * sin(depth * 22.0 + noise_a.r * 5.0);
	vec3 mature = mix(col_deep * 0.85, col_myc * 0.4, 0.1 + 0.3 * band + 0.3 * (1.0 - thick));
	vec3 myc = mix(mature, col_myc * 0.85, young);
	myc = mix(myc, mix(col_hot, col_myc, 0.25), fresh * 0.75);
	myc = mix(myc, col_symbiont * 0.6, clamp(symbiont, 0.0, 1.0) * 0.6);
	myc *= mix(0.6 + 0.62 * fiber, 1.0, fresh * 0.6);
	// The finale sinks the mat so the burning veins carry the picture.
	myc *= 1.0 - 0.45 * takeover;

	// Relief: mat and veins are a height field lit from the upper left.
	float height = a.r * 0.5 + vein * 1.1;
	vec2 slope = vec2(ax.r * 0.5 + bx.a * 1.1, ay.r * 0.5 + by.a * 1.1) - height;
	float light = dot(slope, vec2(0.6, 0.8));
	myc *= clamp(1.0 + light * 2.2, 0.35, 1.9);

	// Veins: twigs are thin and dim, trunks wide and bright. Pulses run out along them.
	float twig = smoothstep(0.1, 0.34, vein);
	float trunk = smoothstep(0.34, 0.72, vein);
	float wave = 0.5 + 0.5 * sin(depth * 60.0 - pulse_phase + noise_a.g * 1.5);
	float pulse = wave * wave * wave * wave;
	vec3 vein_col = mix(col_myc, col_hot, 0.18 + 0.5 * trunk);
	float vein_light = twig * 0.3 + trunk * 0.55;
	vein_light *= 0.72 + 0.75 * pulse * (0.35 + trunk);
	myc = myc * (1.0 - 0.6 * trunk) + vein_col * vein_light;
	myc += col_myc * vein_glow * (0.22 + 0.3 * pulse);
	// A surge is golden sap that races through the trunks.
	myc += col_sap * surge * (trunk * (0.25 + 0.8 * pulse) + vein_glow * 0.18);
	// Under the lamp the colony fluoresces before it burns.
	myc += (col_hot * 0.3 + col_lamp * 0.3) * beam * (0.5 + 0.5 * fiber);
	col = mix(col, myc, body);

	// A bright living rim where the colony is still growing.
	float rim_line = body * (1.0 - smoothstep(0.5, 0.86, a.r));
	col += col_myc * rim_line * (0.1 + 0.55 * young);

	// Scars: dry amber craters where nutrients were eaten.
	float scar_rim = smoothstep(0.5, 0.75, a.a);
	float scar = smoothstep(0.12, 0.3, a.a);
	col = mix(col, col * vec3(0.5, 0.42, 0.4), scar * (1.0 - scar_rim) * 0.75);
	col += col_sap * vec3(0.5, 0.36, 0.22) * scar_rim * (0.28 + 0.3 * fiber);

	// Rival bacteria: wet, blobby, slowly breathing.
	float wobble = 0.06 * sin(t * 2.0 + noise_a.g * 12.0);
	float rival = smoothstep(0.24 + wobble, 0.5 + wobble, a.g);
	float rival_core = smoothstep(0.6, 1.0, a.g);
	float wet = dot(vec2(ax.g, ay.g) - a.g, vec2(0.6, 0.8));
	vec3 rival_col = col_rival * (0.4 + 0.4 * rival_core + 0.4 * noise_b);
	rival_col *= clamp(1.0 + wet * 2.4, 0.4, 2.0);
	col = mix(col, rival_col, rival);
	col += col_rival * rival * (1.0 - rival_core) * 0.25;

	// The borders of the beam burn through everything: the lamp is the danger here.
	col = mix(col, col_lamp, beam * 0.3 * (1.0 - takeover));
	col += mix(col_lamp, vec3(1.0), 0.45) * lamp_edge * 0.85;

	// Takeover: light runs out along the veins, not as a circle, and leaves them burning.
	if (takeover > 0.0) {
		// The newest cells are the crest: the overgrowth reveals the dish from the origin.
		float front = takeover * 1.6;
		float passed = smoothstep(front + 0.05, front - 0.25, depth);
		float behind = (depth - front * 0.75) * 9.0;
		float crest = exp(-behind * behind) * (1.0 - takeover);
		float stem = smoothstep(0.6, 0.95, vein);
		vec3 blaze = mix(col_myc, col_sap, trunk);
		blaze = mix(blaze, vec3(1.0, 0.96, 0.84), stem);
		col += body * passed * blaze * (twig * 0.16 + trunk * 0.5 + stem * 0.5) * (0.7 + 0.5 * pulse);
		col += body * passed * mix(col_sap, col_hot, 0.3) * vein_glow * vein_glow * 0.5;
		col += body * col_hot * crest * (0.2 + 0.8 * twig + 0.3 * fiber);
	}

	// Glass: shadow under the rim, the rim itself, two reflections.
	float inside = smoothstep(DISH_R + 0.004, DISH_R - 0.004, r);
	col *= 1.0 - 0.6 * smoothstep(DISH_R - 0.09, DISH_R, r);
	float rim = smoothstep(DISH_R - 0.006, DISH_R + 0.006, r) * smoothstep(1.0, 0.985, r);
	float rim_light = clamp(0.5 + 0.5 * dot(normalize(p + vec2(0.0001)), vec2(-0.6, -0.8)), 0.0, 1.0);
	vec3 rim_col = mix(col_rim * 0.12, col_rim, pow(rim_light, 5.0));
	rim_col += col_rim * 0.38 * pow(1.0 - rim_light, 8.0);
	rim_col *= 0.7 + 0.3 * smoothstep(DISH_R, DISH_R + 0.02, r);
	vec3 out_col = mix(rim_col, col, inside);
	float shine_ang = atan(p.y, p.x);
	float shine = smoothstep(0.035, 0.0, abs(r - 0.86)) * smoothstep(0.5, 0.0, abs(shine_ang + 2.2));
	shine += smoothstep(0.02, 0.0, abs(r - 0.8)) * smoothstep(0.22, 0.0, abs(shine_ang - 0.95)) * 0.6;
	out_col += col_rim * shine * 0.12 * inside;
	out_col *= 1.0 - dim * 0.6;

	float alpha = max(inside, rim);
	// Soft drop shadow of the dish on the bench.
	float shadow = smoothstep(1.06, 0.98, length(p - vec2(0.012, 0.02))) * 0.55;
	float coverage = max(alpha, shadow * (1.0 - alpha));
	COLOR = vec4(out_col * (alpha / max(coverage, 0.001)), coverage);
}
