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
// 1 while the colony is led, 0 when the mat has fallen asleep and only creeps.
uniform float awake = 1.0;
uniform float takeover = 0.0;
// Blows that run through the mat as a ring of light: centre, radius, brightness.
uniform vec4 ripples[4];
// The last stand: gold burns in the veins, more and more.
uniform float stand = 0.0;
// How finished the dish is. Growth that is old and has no open ground near it steps back then:
// one quiet tone, so that the front, the threats and the heart of the colony lead.
uniform float settle = 0.0;
// Where danger is: x, y and radius (-1..1 of the dish) and how strong. The mat pulls its light
// away from there (ThreatPools).
uniform vec4 pools[12];
uniform int pool_count = 0;
// The sides of the forks. Edge: 1 ragged net, -1 plump cushion. Skin: 1 plates, -1 thorns.
uniform float look_edge = 0.0;
uniform float look_skin = 0.0;
uniform float motion = 1.0;
uniform float dim = 0.0;
// Cold room: heat coils as x, y, radius (all -1..1 of the dish) and heat 0..1.
uniform float cold = 0.0;
uniform vec4 coils[3];
uniform vec3 col_heat : source_color = vec3(1.0, 0.55, 0.25);
// Bioreactor: signed speed of the current and how far it has turned.
uniform float stream = 0.0;
uniform float stream_phase = 0.0;
// Dishes with a virus read the symbiont channel as sickness.
uniform float virus = 0.0;
uniform vec3 col_sick : source_color = vec3(0.9, 1.0, 0.3);
// Consumed for good: the glass of the last dish cracks.
uniform float crack = 0.0;

const float SIZE = 192.0;
const float TEXEL = 1.0 / 192.0;
const float DISH_R = 0.948;
// Where the gel meets the glass wall.
const float GEL_R = 0.905;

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

vec2 hash2(vec2 cell) {
	vec3 q = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

vec2 rotate(vec2 v, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	return vec2(v.x * c - v.y * s, v.x * s + v.y * c);
}

// The liquid of the bioreactor. Two layers of the same pattern take turns being wound up
// by the current, so the swirl never stretches to threads.
float swirl(vec2 p, float r) {
	float speed = sin(PI * clamp(r, 0.0, 1.0)) / max(r, 0.12);
	float sum = 0.0;
	for (int i = 0; i < 2; i++) {
		float phase = fract(stream_phase + float(i) * 0.5);
		vec2 at = rotate(p, -(phase - 0.5) * speed * 1.1 * sign(stream + 0.0001));
		vec2 dir = normalize(vec2(-at.y, at.x) + vec2(0.0001)) * 0.03;
		float streak = texture(noise_tex, at * 1.5 + float(i) * 0.37).r;
		streak += texture(noise_tex, (at + dir) * 1.5 + float(i) * 0.37).r;
		streak += texture(noise_tex, (at - dir) * 1.5 + float(i) * 0.37).r;
		sum += streak / 3.0 * (1.0 - abs(phase * 2.0 - 1.0));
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
	float noise_b = texture(noise_tex, guv * 7.0 + vec2(0.37, 0.11)).r;
	float noise_c = texture(noise_tex, guv * 7.0 + vec2(0.81, 0.53)).r;
	// A slow warp bends every line a little, so nothing follows the grid.
	vec2 uv = guv + (vec2(noise_b, noise_c) - 0.5) * TEXEL * 1.5;

	vec4 a = smooth_cells(state_a, uv);
	vec4 b = smooth_cells(state_b, uv);
	vec2 ox = vec2(TEXEL * 1.1, 0.0);
	vec2 oy = vec2(0.0, TEXEL * 1.1);
	// The slopes of the relief. Simple graphics takes them with single taps against a plain
	// middle: a little rougher, a third of the samples of the whole picture.
#ifdef SIMPLE
	vec3 ax = a.rgb + (texture(state_a, uv + ox * 1.5).rgb - texture(state_a, uv - ox * 1.5).rgb) * 0.34;
	vec3 ay = a.rgb + (texture(state_a, uv + oy * 1.5).rgb - texture(state_a, uv - oy * 1.5).rgb) * 0.34;
	vec4 bx = b + (texture(state_b, uv + ox * 1.5) - texture(state_b, uv - ox * 1.5)) * 0.34;
	vec4 by = b + (texture(state_b, uv + oy * 1.5) - texture(state_b, uv - oy * 1.5)) * 0.34;
	const int SPOKES = 4;
	const int TAPS = 1;
	const float STRIDE = 3.6;
#else
	vec3 ax = smooth_cells(state_a, uv + ox).rgb;
	vec3 ay = smooth_cells(state_a, uv + oy).rgb;
	vec4 bx = smooth_cells(state_b, uv + ox);
	vec4 by = smooth_cells(state_b, uv + oy);
	const int SPOKES = 8;
	const int TAPS = 4;
	const float STRIDE = 1.2;
#endif

	// Wide rings: light around everything alive, thickness of the mat, glow of the veins.
	vec2 halo = vec2(0.0);
	float vein_glow = 0.0;
	const float WEIGHT = 8.0 / float(SPOKES);
	for (int i = 0; i < SPOKES; i++) {
		float turn = float(i) * TAU / float(SPOKES) + 0.2;
		vec2 dir = vec2(cos(turn), sin(turn)) * TEXEL;
		halo += texture(state_a, uv + dir * 3.5).rg * 0.075 * WEIGHT;
		halo += texture(state_a, uv + dir.yx * 8.0).rg * 0.05 * WEIGHT;
		vein_glow += texture(state_b, uv + dir * 2.2).a * 0.125 * WEIGHT;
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
	for (int i = -TAPS; i <= TAPS; i++) {
		fiber += texture(fiber_tex, (uv + along * TEXEL * float(i) * STRIDE) * 5.0).r;
	}
	fiber = clamp((fiber / float(TAPS * 2 + 1) - 0.5) * 3.6 + 0.5, 0.0, 1.0);

	// The gel: light falls in from the upper left, sinks into it and gathers again at the
	// far wall. Two depths of the same grain slide against each other, which gives it a
	// bottom.
	vec2 from_light = p - vec2(-0.34, -0.42);
	float pool = exp(-dot(from_light, from_light) * 1.5);
	float far_wall = smoothstep(0.45, 1.0, r) * clamp(dot(p, vec2(0.6, 0.8)), 0.0, 1.0);
	float grain_low = texture(noise_tex, guv * 3.1 + vec2(0.21, 0.67)).r;
	float grain_deep = texture(noise_tex, guv * 1.3 + p * 0.05 + vec2(0.63, 0.12)).r;
	vec3 col = col_agar * (0.66 + 1.15 * pool + 0.9 * far_wall * far_wall);
	col *= 0.82 + 0.36 * grain_low + 0.3 * (grain_deep - 0.5);
	// Fine pour lines of the gel, a hair of light each.
	float pour = texture(fiber_tex, vec2(r * 2.6, 0.31) + noise_a.xy * 0.05).r;
	col += col_agar * smoothstep(0.62, 0.8, pour) * 0.22;
	// Trapped air bubbles deep in the gel.
	vec2 bubble_at = guv * 17.0;
	vec2 bubble_id = floor(bubble_at);
	vec2 bubble_rnd = hash2(bubble_id);
	vec2 bubble_off = fract(bubble_at) - 0.25 - bubble_rnd * 0.5;
	float bubble_r = 0.05 + 0.1 * bubble_rnd.y;
	float bubble = smoothstep(bubble_r, bubble_r - 0.04, length(bubble_off)) * step(0.72, bubble_rnd.x);
	float bubble_lit = smoothstep(bubble_r * 0.7, 0.0, length(bubble_off + bubble_r * 0.4));
	col += col_rim * bubble * (0.018 + 0.1 * bubble_lit);

	if (stream != 0.0) {
		float flow_light = swirl(p, r);
		float thread = smoothstep(0.52, 0.72, flow_light);
		col *= 0.62 + 0.85 * flow_light;
		col += col_rim * thread * 0.085 * smoothstep(0.03, 0.2, r);
	}

	// Heat coils under the glass and the frost everywhere else.
	float warmth = 0.0;
	if (cold > 0.0) {
		float wire = 0.0;
		for (int i = 0; i < 3; i++) {
			vec2 from_coil = p - coils[i].xy;
			float coil_r = length(from_coil);
			float turn = atan(from_coil.y, from_coil.x) / TAU;
			float reach = clamp((coils[i].z - coil_r) / 0.094 + 0.5, 0.0, 1.0);
			warmth = max(warmth, reach * coils[i].w);
			float spiral = abs(fract(coil_r * 13.0 - turn) - 0.5) * 2.0;
			float line = smoothstep(0.62, 0.9, spiral) * smoothstep(coils[i].z * 0.92, coils[i].z * 0.86, coil_r);
			col += vec3(0.05, 0.055, 0.06) * line * 0.8;
			wire += line * coils[i].w;
			float edge = smoothstep(0.012, 0.0, abs(coil_r - coils[i].z)) * coils[i].w;
			col += col_heat * edge * (0.35 + 0.25 * noise_b);
			col += col_heat * coils[i].w * reach * 0.075;
		}
		col += col_heat * wire * 0.5;
		float needles = texture(fiber_tex, guv * 6.0 + noise_a.xy * 0.4).r;
		float rime = smoothstep(0.52, 0.78, needles) * smoothstep(0.35, 0.6, noise_a.g + r * 0.25);
		col += col_rim * rime * (1.0 - warmth) * 0.1;
	}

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

	// Antibiotic disc: pale haze with a dotted ring pattern. In the cold the same channel
	// is ice.
	float anti_mask = smoothstep(0.15, 0.7, a.b) * (1.0 - step(0.001, cold));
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
	float ragged = max(look_edge, 0.0);
	float plump = max(-look_edge, 0.0);
	float plated = max(look_skin, 0.0);
	float thorny = max(-look_skin, 0.0);
	float hairs = 0.2 * (1.0 + 0.55 * ragged + 0.25 * thorny) * (1.0 - 0.8 * plump);
	float body = smoothstep(0.3, 0.52, a.r + (fiber - 0.5) * hairs * (1.0 - a.r * 0.7));
	float seconds = max(birth_now - birth, 0.0) * 51.0;
	float fresh = exp(-seconds * 1.1) * (1.0 - takeover);
	float young = exp(-seconds * 0.22);
	float thick = smoothstep(0.35, 1.0, halo.r);
	// Old growth sinks into a deep tone, bands of it drift with the distance from the origin.
	float band = 0.5 + 0.5 * sin(depth * 22.0 + noise_a.r * 5.0);
	vec3 mature = mix(col_deep * 0.85, col_myc * 0.4, 0.1 + 0.3 * band + 0.3 * (1.0 - thick));
	vec3 myc = mix(mature, col_myc * 0.85, young);
	myc = mix(myc, mix(col_hot, col_myc, 0.25), fresh * 0.75);
	float marked = clamp(symbiont, 0.0, 1.0);
	myc = mix(myc, col_symbiont * 0.6, marked * 0.6 * (1.0 - virus) * (1.0 - 0.8 * settle));
	// Growth in the cold is stiff and pale.
	float chill = step(0.001, cold) * (1.0 - warmth) * (1.0 - takeover);
	myc = mix(myc, vec3(dot(myc, vec3(0.3, 0.5, 0.2))) * vec3(0.7, 0.9, 1.15), chill * 0.45);
	myc *= mix(0.6 + 0.62 * fiber, 1.0, max(fresh * 0.6, plump * 0.7));
	// Growth that is done: old and closed all around. Trunks close to the first spore keep more.
	float closed = smoothstep(0.7, 0.97, halo.r + halo.g * 0.5);
	float calm = settle * closed * (1.0 - smoothstep(0.45, 0.85, young)) * (1.0 - takeover);
	float heart = exp(-depth * depth * 60.0);
	vec3 quiet = mix(col_deep, col_myc * 0.3, 0.3 + 0.14 * band) * 0.94;
	myc = mix(myc, quiet * (0.86 + 0.28 * fiber), calm * 0.9);
	fiber = mix(fiber, 0.5, calm * 0.6);
	// A cushion stands in round tufts, a net lets the gel show through.
	float tuft = smoothstep(0.3, 0.72, noise_c);
	myc *= 1.0 + plump * (0.75 * tuft - 0.22);
	myc += col_myc * plump * tuft * 0.1;
	myc *= 1.0 - 0.3 * ragged * (1.0 - fiber);
	// Armor: plates with a dark joint and a lit edge.
	float joint = abs(fract(depth * 24.0 + noise_b * 0.9) - 0.5) * 2.0;
	myc *= 1.0 - 0.6 * plated * smoothstep(0.8, 0.95, joint);
	myc += col_rim * plated * smoothstep(0.62, 0.8, joint) * smoothstep(0.92, 0.8, joint) * 0.22;
	// The finale sinks the mat so the burning veins carry the picture.
	myc *= 1.0 - 0.45 * takeover;

	// Relief: mat and veins are a height field lit from the upper left.
	float height = a.r * 0.5 + vein * 1.1;
	vec2 slope = vec2(ax.r * 0.5 + bx.a * 1.1, ay.r * 0.5 + by.a * 1.1) - height;
	float light = dot(slope, vec2(0.6, 0.8));
	myc *= clamp(1.0 + light * (2.2 + 1.6 * plump) * (1.0 - 0.55 * calm), 0.35, 1.9);

	// Veins: twigs are thin and dim, trunks wide and bright. Pulses run out along them.
	float twig = smoothstep(0.1, 0.34, vein);
	float trunk = smoothstep(0.34, 0.72, vein);
	float wave = 0.5 + 0.5 * sin(depth * 60.0 - pulse_phase + noise_a.g * 1.5);
	// A broad, soft wave: sap that flows, not a light that blinks.
	float pulse = wave * wave;
	vec3 vein_col = mix(col_myc, col_hot, 0.18 + 0.5 * trunk);
	vein_col = mix(vein_col, col_rival, thorny * 0.5 * (1.0 - trunk));
	vein_col = mix(vein_col, col_sap * 1.15, stand * 0.75 * (1.0 - 0.7 * calm));
	vein_col = mix(vein_col, col_myc * 0.8, calm * 0.92 * (1.0 - heart));
	float vein_light = (twig * 0.3 + trunk * 0.55) * (1.0 + 0.4 * ragged - 0.35 * plump);
	vein_light *= 0.86 + 0.3 * pulse * (0.35 + trunk);
	// Twigs sink into the mat, trunks stay as its bones, the heart keeps its light.
	vein_light *= 1.0 - calm * (1.0 - 0.75 * heart) * mix(0.84, 0.62, trunk);
	myc = myc * (1.0 - 0.6 * trunk) + vein_col * vein_light;
	float lit_veins = 1.0 - 0.86 * calm * (1.0 - 0.8 * heart);
	myc += col_myc * vein_glow * (0.3 + 0.12 * pulse) * lit_veins;
	// A surge is golden sap that races through the trunks.
	myc += col_sap * surge * (trunk * (0.5 + 0.25 * pulse) + vein_glow * 0.18) * lit_veins;
	float gold = trunk * (0.34 + 0.2 * pulse) + twig * 0.06 + vein_glow * 0.14;
	myc += col_sap * stand * gold * lit_veins * lit_veins;
	// A blow far away or close by: the picture stands still, the colony carries it.
	for (int i = 0; i < 4; i++) {
		if (ripples[i].w > 0.0) {
			float off = (length(p - ripples[i].xy) - ripples[i].z) * 9.0;
			float ring = exp(-off * off) * ripples[i].w * 0.65;
			myc += (col_hot * (0.1 + 0.5 * twig + 0.4 * trunk) + col_myc * 0.25) * ring;
		}
	}
	// Under the lamp the colony fluoresces before it burns.
	myc += (col_hot * 0.3 + col_lamp * 0.3) * beam * (0.5 + 0.5 * fiber);
	// Sick growth: black pits in acid yellow that boils along the front.
	float sick = marked * virus * (1.0 - takeover);
	float boil = 0.5 + 0.5 * sin(noise_c * 11.0 + noise_a.g * 7.0 - t * 4.0);
	myc = mix(myc, col_sick * (0.12 + 0.95 * boil * boil), sick * 0.92);
	// A sleeping mat loses its light and its color.
	float dull = (1.0 - awake) * (1.0 - takeover);
	myc = mix(myc, vec3(dot(myc, vec3(0.3, 0.5, 0.2))), dull * 0.45) * (1.0 - 0.38 * dull);
	// The mat pulls its light away from what threatens it.
	float danger = smoothstep(0.0, 0.42, halo.g);
	for (int i = 0; i < pool_count; i++) {
		float away_from = length(p - pools[i].xy);
		float inside_pool = smoothstep(pools[i].z * 2.1, pools[i].z * 0.9, away_from);
		danger = max(danger, inside_pool * pools[i].w);
	}
	danger *= 1.0 - takeover;
	float grey = dot(myc, vec3(0.3, 0.5, 0.2));
	myc = mix(myc, mix(vec3(grey), col_deep, 0.5) * 0.42, danger * (0.45 + 0.4 * settle));
	col = mix(col, myc, body);

	// A bright living rim where the colony is still growing.
	float rim_line = body * (1.0 - smoothstep(0.5, 0.86, a.r));
	vec3 rim_glow = mix(col_myc, col_rival, thorny * 0.75);
	rim_glow = mix(rim_glow, col_rim, plated * 0.7);
	col += rim_glow * rim_line * (0.1 + 0.55 * young) * (1.0 - 0.35 * ragged) + rim_glow * rim_line * 0.22 * (plated + thorny);
	// Late in a run the open edge is where the work is: it leads.
	col += mix(rim_glow, col_hot, 0.35) * rim_line * settle * 0.55 * (1.0 - takeover);

	// Scars: dry amber craters where nutrients were eaten.
	float scar_rim = smoothstep(0.5, 0.75, a.a);
	float scar = smoothstep(0.12, 0.3, a.a);
	col = mix(col, col * vec3(0.5, 0.42, 0.4), scar * (1.0 - scar_rim) * 0.45);
	col += col_sap * vec3(0.5, 0.36, 0.22) * scar_rim * (0.1 + 0.14 * fiber);

	// Ice: a pale slab with facets, lit edges and the colony frozen in below.
	if (cold > 0.0) {
		float ice = smoothstep(0.22, 0.52, a.b + (fiber - 0.5) * 0.12);
		vec2 ice_slope = vec2(ax.b, ay.b) - a.b;
		float facet = texture(noise_tex, guv * 11.0 + vec2(noise_b * 0.25, 0.0)).g;
		float ice_light = clamp(0.5 + dot(ice_slope, vec2(0.6, 0.8)) * 2.6 + (facet - 0.5) * 1.5, 0.0, 1.4);
		vec3 ice_col = mix(vec3(0.26, 0.46, 0.6), vec3(0.8, 0.95, 1.0), ice_light * ice_light);
		col *= 1.0 - 0.45 * smoothstep(0.02, 0.3, a.b) * (1.0 - ice);
		col = mix(col, ice_col, ice * 0.88);
		float ice_edge = ice * (1.0 - smoothstep(0.45, 0.8, a.b));
		col += vec3(0.65, 0.9, 1.0) * ice_edge * 0.35;
	}

	// Rival bacteria: wet, blobby, slowly breathing.
	float wobble = 0.06 * sin(t * 2.0 + noise_a.g * 12.0);
	float rival = smoothstep(0.24 + wobble, 0.5 + wobble, a.g);
	float rival_core = smoothstep(0.6, 1.0, a.g);
	float wet = dot(vec2(ax.g, ay.g) - a.g, vec2(0.6, 0.8));
	// A dark slick with folds, like a real colony of bacteria: the edge and the folds carry the
	// color, wet light runs along them.
	vec2 fold_at = guv * 6.5 + (vec2(noise_a.g, noise_b) - 0.5) * 0.5;
	float fold_a = texture(noise_tex, fold_at).r;
	float fold_b = texture(noise_tex, fold_at + vec2(0.012, 0.016)).r;
	float fold = 1.0 - smoothstep(0.0, 0.2, abs(fold_a - 0.5));
	float gloss = clamp((fold_a - fold_b) * 5.0, 0.0, 1.0);
	vec3 rival_col = col_rival * (0.24 + 0.16 * noise_b + 0.5 * fold * (0.4 + 0.6 * rival_core));
	rival_col *= clamp(1.0 + wet * 2.4, 0.4, 2.0);
	rival_col += (col_rival * 0.5 + 0.5) * gloss * 0.3 * rival_core;
	col = mix(col, rival_col, rival);
	// Its edge is lit, the more the calmer the mat around it is.
	col += col_rival * rival * (1.0 - rival_core) * (0.5 + 0.35 * settle);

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

	// Glass. The gel climbs the wall a little, behind it stands the wall with its own
	// thickness: a dark gap, a lit inner edge, the body of the glass and a bright lip.
	float inside = smoothstep(DISH_R + 0.003, DISH_R - 0.003, r);
	float rim_light = clamp(0.5 + 0.5 * dot(normalize(p + vec2(0.0001)), vec2(-0.6, -0.8)), 0.0, 1.0);
	float toward = pow(rim_light, 5.0);
	float away = pow(1.0 - rim_light, 6.0);
	col *= 1.0 - 0.62 * smoothstep(GEL_R - 0.09 * (0.4 + rim_light), GEL_R + 0.02, r);
	float meniscus = smoothstep(0.012, 0.0, abs(r - GEL_R));
	col += col_rim * meniscus * (0.05 + 0.3 * away + 0.12 * toward);
	float wall = smoothstep(GEL_R + 0.008, GEL_R + 0.02, r);
	col += col_rim * wall * (0.03 + 0.12 * away);
	float rim = smoothstep(DISH_R - 0.004, DISH_R + 0.004, r) * smoothstep(1.0, 0.99, r);
	float across = clamp((r - DISH_R) / (1.0 - DISH_R), 0.0, 1.0);
	vec3 rim_col = col_rim * (0.07 + 0.05 * noise_a.g);
	rim_col += col_rim * smoothstep(0.2, 0.0, abs(across - 0.14)) * (0.12 + 0.75 * toward + 0.35 * away);
	rim_col += col_rim * smoothstep(0.24, 0.0, abs(across - 0.78)) * (0.1 + 1.0 * toward + 0.22 * away);
	rim_col += col_rim * 0.3 * toward * smoothstep(0.5, 0.0, abs(across - 0.45));
	// The colony lends its light to the glass next to it.
	rim_col += col_myc * texture(state_a, normalize(p) * 0.44 + 0.5).r * 0.16;
	vec3 out_col = mix(rim_col, col, inside);

	// Reflections on the lid: the window of the lab and a thin line opposite.
	float shine_ang = atan(p.y, p.x);
	vec2 pane = rotate(p - vec2(-0.47, -0.56), 0.72);
	pane.y += pane.x * pane.x * 0.9;
	float window = smoothstep(0.2, 0.185, abs(pane.x)) * smoothstep(0.07, 0.055, abs(pane.y));
	window *= smoothstep(0.004, 0.012, abs(pane.x)) * smoothstep(0.9, 0.86, r);
	float shine = window * (0.35 + 0.65 * smoothstep(0.07, -0.07, pane.y));
	shine += smoothstep(0.012, 0.0, abs(r - 0.872)) * smoothstep(0.62, 0.0, abs(shine_ang - 0.95)) * 0.8;
	out_col += col_rim * shine * 0.1 * inside;

	// Breath on the cool side of the glass: droplets that catch the light.
#ifndef SIMPLE
	{
		float zone = smoothstep(0.7, 0.93, r) * smoothstep(0.42, 0.62, noise_a.r + 0.16 * away);
		zone = max(zone, step(0.001, cold) * smoothstep(0.62, 0.9, r) * 0.9);
		for (int i = 0; i < 2; i++) {
			vec2 drop_at = guv * (i == 0 ? 46.0 : 78.0);
			vec2 rnd = hash2(floor(drop_at) + float(i) * 57.0);
			vec2 off = fract(drop_at) - 0.3 - rnd * 0.4;
			float drop_r = 0.1 + 0.22 * rnd.x * rnd.y;
			float drop = smoothstep(drop_r, drop_r - 0.07, length(off)) * step(0.35, rnd.x);
			float glint = smoothstep(drop_r * 0.5, 0.0, length(off + vec2(0.35) * drop_r));
			float rest = smoothstep(-0.2, 1.0, dot(off, vec2(0.7)) / drop_r);
			out_col = mix(out_col, out_col * 0.82, drop * zone * inside * 0.8);
			out_col += col_rim * drop * zone * inside * (glint * 0.5 + rest * 0.1);
		}
	}
#endif

	// The last dish breaks: cracks run in from the rim, light comes through.
	if (crack > 0.0) {
		// Long rays that jitter along their way, tied by short chords.
		float turn = atan(p.y, p.x) / 6.28318 * 17.0 + 17.0;
		float jag = texture(noise_tex, vec2(r * 0.55, floor(turn) * 0.137)).r - 0.5;
		jag += (texture(noise_tex, vec2(r * 2.3, floor(turn) * 0.311)).r - 0.5) * 0.35;
		float ray = fract(turn) - 0.5 + jag * 0.9;
		vec2 rnd_ray = hash2(vec2(floor(turn), 5.0));
		vec2 rnd_link = hash2(vec2(floor(turn), 9.0));
		float wide = ray * r * 6.28318 / 17.0;
		float split = smoothstep(0.0055, 0.0012, abs(wide)) * step(0.55 * rnd_ray.x, r);
		float chord = r - (0.5 + 0.42 * rnd_link.x) - (fract(turn) - 0.5) * (rnd_link.y - 0.5) * 0.3;
		split = max(split, smoothstep(0.004, 0.001, abs(chord)) * step(rnd_ray.y, 0.6));
		float shade = smoothstep(0.02, 0.0, abs(wide + 0.006)) * step(0.55 * rnd_ray.x, r);
		float reached = smoothstep(1.0 - crack * 1.1, 1.04 - crack * 1.1, r);
		out_col *= 1.0 - 0.5 * shade * reached;
		out_col += mix(col_hot, vec3(1.0), 0.5) * split * reached * 0.9;
	}
	out_col *= 1.0 - dim * 0.6;

	float alpha = max(inside, rim);
	// Soft drop shadow of the dish on the bench.
	float shadow = smoothstep(1.06, 0.97, length(p - vec2(0.014, 0.024))) * 0.7;
	float coverage = max(alpha, shadow * (1.0 - alpha));
	COLOR = vec4(out_col * (alpha / max(coverage, 0.001)), coverage);
}
