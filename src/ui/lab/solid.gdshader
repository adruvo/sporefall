shader_type canvas_item;
// One solid part of a thing on the bench: a box, a disc or a ring with a round edge, lit from
// the upper left like the bench. The edge is a quarter circle as wide as the bevel, so the same
// few lines make a flat case, a ball, a rod or a pipe. Each part throws its own shadow. Painted
// once into the picture of the bench; only the glass in front of moving parts is drawn live.

uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;
// 0 box, 1 disc, 2 ring
uniform int shape = 0;
// 0 paint, 1 metal, 2 wood, 3 glass, 4 rubber, 5 paper
uniform int stuff = 0;
uniform vec2 extent = vec2(100.0, 60.0);
uniform float margin = 40.0;
uniform float corner = 12.0;
uniform float bevel = 12.0;
// Width of a ring, from its middle line to its edge.
uniform float thick = 8.0;
uniform vec3 tint : source_color = vec3(0.4, 0.3, 0.2);
uniform vec3 light : source_color = vec3(1.0, 0.93, 0.8);
// What the colony throws on the side that faces the dish.
uniform vec3 spill : source_color = vec3(0.1, 0.8, 0.6);
uniform vec2 spill_from = vec2(1.0, 0.0);
// Set into the ground instead of standing on it.
uniform float sunk = 0.0;
uniform float wear = 0.4;
uniform float drop = 14.0;
uniform float seed = 0.0;

float grain(vec2 at) {
	return texture(grain_tex, at + seed * 0.37).r;
}

float field(vec2 p) {
	if (shape == 0) {
		vec2 q = abs(p) - extent + corner;
		return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
	}
	if (shape == 1) {
		return length(p) - extent.x;
	}
	return abs(length(p) - extent.x + thick) - thick;
}

// A window with a crossbar, as it shows in something round and polished.
float window(vec2 n) {
	vec2 q = n - vec2(-0.42, -0.5);
	q = vec2(q.x * 0.82 - q.y * 0.57, q.x * 0.57 + q.y * 0.82);
	float pane = smoothstep(0.24, 0.2, abs(q.x)) * smoothstep(0.17, 0.13, abs(q.y));
	return pane * smoothstep(0.012, 0.03, abs(q.x));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * (extent + margin);
	float sd = field(p);
	float inside = smoothstep(0.8, -0.8, sd);
	// Soft and long away from the lamp, dark where the thing touches the bench.
	float far = field(p - vec2(0.55, 1.0) * drop);
	float shadow = 0.5 * smoothstep(drop * 1.5, -drop * 0.8, far);
	shadow = max(shadow, 0.55 * smoothstep(drop * 0.5, 0.0, sd));
	shadow *= step(0.01, drop);
	if (stuff == 3) {
		shadow *= 0.35;
	}

	float t = clamp(-sd / bevel, 0.0, 1.0);
	vec2 slope = vec2(field(p + vec2(1.0, 0.0)) - field(p - vec2(1.0, 0.0)),
			field(p + vec2(0.0, 1.0)) - field(p - vec2(0.0, 1.0)));
	slope = slope / max(length(slope), 0.001) * (1.0 - t);
	slope *= 1.0 - 2.0 * sunk;
	float rough = grain(p / 90.0) - 0.5;
	float fine = grain(p / 26.0 + 0.3) - 0.5;
	vec3 n = normalize(vec3(slope, sqrt(max(1.0 - dot(slope, slope), 0.0)) + 0.02));
	vec3 lamp = normalize(vec3(-0.52, -0.68, 0.62));
	float diffuse = max(dot(n, lamp), 0.0);
	vec3 half_way = normalize(lamp + vec3(0.0, 0.0, 1.0));
	float shine = max(dot(n, half_way), 0.0);
	float edge = 1.0 - t;
	vec3 col = tint;
	float alpha = 1.0;

	if (stuff == 0 || stuff == 4) {
		col *= 1.0 + 0.3 * rough + 0.16 * fine;
		if (stuff == 0) {
			// Paint chips off the edges first and shows the metal under it.
			float chip = smoothstep(0.62 - 0.2 * wear, 0.68 - 0.2 * wear, grain(p / 60.0 + 0.7) + 0.24 * edge - 0.1);
			chip *= smoothstep(0.1, 0.55, edge) * wear * 1.4;
			vec3 bare = mix(vec3(0.42, 0.4, 0.37), vec3(0.36, 0.17, 0.08), smoothstep(0.35, 0.8, wear));
			col = mix(col, bare, clamp(chip, 0.0, 1.0));
			float scratch = smoothstep(0.022, 0.0, abs(grain(vec2(p.x + p.y * 0.35, p.y * 7.0) / 620.0) - 0.5));
			col += vec3(0.1) * scratch * wear * smoothstep(0.45, 0.6, grain(p / 210.0));
			// Dirt runs down and gathers at the lower edge.
			float dirt = smoothstep(0.35, 0.75, grain(vec2(p.x / 60.0, p.y / 420.0)));
			col *= 1.0 - 0.45 * wear * dirt * (0.35 + 0.65 * smoothstep(-0.4, 1.0, p.y / extent.y));
		}
		float gloss = stuff == 0 ? 0.42 : 0.12;
		col = col * (0.24 + 1.05 * diffuse * light) + light * pow(shine, stuff == 0 ? 34.0 : 9.0) * gloss;
	} else if (stuff == 1) {
		float brushed = grain(vec2(p.x / 420.0, p.y / 9.0)) - 0.5;
		float sky = smoothstep(-0.75, 0.9, -n.y * 0.8 - n.x * 0.35 + 0.22 * brushed);
		col *= 0.28 + 1.35 * sky + 0.3 * brushed * (1.0 - edge);
		// A dark horizon is what makes a round thing look like metal.
		float horizon = n.y * 0.8 + n.x * 0.35;
		col *= 1.0 - 0.55 * exp(-pow((horizon - 0.18) * 5.0, 2.0));
		col = mix(col, vec3(0.3, 0.13, 0.05) * (0.5 + diffuse), wear * smoothstep(0.52, 0.72, grain(p / 75.0) + 0.12 * edge));
		col = col * (0.6 + 0.55 * light * diffuse) + light * pow(shine, 60.0) * 0.8;
	} else if (stuff == 2) {
		float wave = grain(vec2(p.x / 900.0, p.y / 120.0)) * 5.0;
		float ring = 0.5 + 0.5 * sin(wave * 8.0 + p.y * 0.09);
		float pore = grain(vec2(p.x / 260.0, p.y / 8.0)) - 0.5;
		col *= 0.72 + 0.42 * ring + 0.7 * pore;
		col = mix(col, tint * 1.7, wear * 0.5 * smoothstep(0.3, 0.8, edge) * smoothstep(0.4, 0.6, grain(p / 50.0)));
		col = col * (0.26 + 1.05 * diffuse * light) + light * pow(shine, 22.0) * 0.2;
	} else if (stuff == 5) {
		col *= 0.94 + 0.22 * rough + 0.1 * fine;
		float stain = smoothstep(0.03, 0.0, abs(length(p - extent * vec2(0.35, 0.3)) - extent.y * 0.3) / extent.y);
		col *= 1.0 - 0.16 * stain * wear;
		col *= 0.4 + 0.85 * diffuse * light;
	} else {
		// Glass: clear in the middle, thick at the edge, the window in the upper left and the
		// light it gathers on the other side.
		float rim = pow(edge, 2.6);
		float caught = pow(max(dot(slope, vec2(0.6, 0.72)), 0.0), 3.0);
		float glint = window(slope) * 0.75 + pow(shine, 90.0) * 0.6;
		col = tint * (0.3 + 0.7 * rim) + tint * caught * 1.1 + light * glint;
		alpha = clamp(0.07 + 0.72 * rim + 0.5 * caught + glint, 0.0, 1.0);
	}
	float faces = max(dot(n.xy, spill_from), 0.0);
	if (stuff != 3) {
		col += spill * faces * 0.16;
		// Nothing on the bench outshines the dish.
		col *= 0.92;
	}
	if (sunk > 0.5) {
		col *= 0.6 + 0.4 * smoothstep(-extent.y, extent.y * 0.4, p.y);
	}
	float body = inside * alpha;
	float all = body + shadow * (1.0 - body) * (1.0 - inside * step(0.5, float(stuff == 3)) * 0.8);
	COLOR = vec4(col * body / max(all, 0.001), all);
}
