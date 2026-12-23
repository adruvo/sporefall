shader_type canvas_item;
// One mutation: a bead of coloured glass in a metal setting, round or six sided. Grown ones
// glow from inside, those that can be paid wait half lit, the others are dark.

uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;
uniform float radius = 40.0;
uniform float reach = 70.0;
uniform float six = 0.0;
uniform vec3 tint : source_color = vec3(0.2, 0.9, 0.6);
// 0 dark, 1 full of life.
uniform float glow = 0.0;
// 0 plain setting, 1 bright one.
uniform float ring = 0.0;

float field(vec2 p) {
	if (six < 0.5) {
		return length(p) - radius;
	}
	// A hexagon with a point up and round corners.
	vec2 q = abs(p);
	float inner = radius * 0.82;
	return max(q.x, q.x * 0.5 + q.y * 0.866) - inner + 1.0;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * reach;
	float sd = field(p);
	float body = smoothstep(0.8, -0.8, sd);
	float shade = 0.55 * smoothstep(12.0, -6.0, field(p - vec2(4.0, 9.0)));
	float halo = glow * 0.34 * exp(-max(sd, 0.0) / (radius * 0.17));
	vec2 slope = vec2(field(p + vec2(1.0, 0.0)) - field(p - vec2(1.0, 0.0)),
			field(p + vec2(0.0, 1.0)) - field(p - vec2(0.0, 1.0)));
	slope /= max(length(slope), 0.001);
	float wide = radius * 0.16;
	float setting = smoothstep(-wide - 0.8, -wide + 0.8, sd);
	float across = clamp((sd + wide) / wide, 0.0, 1.0) * 2.0 - 1.0;
	float lit = dot(slope * across, vec2(-0.55, -0.83));
	vec3 metal = mix(vec3(0.17, 0.21, 0.21), tint, 0.25 + 0.6 * ring);
	vec3 col_ring = metal * (0.55 + 0.65 * lit) + vec3(1.0) * pow(max(lit, 0.0), 5.0) * (0.35 + 0.5 * ring);
	// The glass is a dome.
	vec2 n = p / (radius - wide);
	float dome = sqrt(max(1.0 - dot(n, n), 0.0));
	float haze = texture(grain_tex, p / 230.0 + tint.rg).r;
	float under = max(dot(n, vec2(0.5, 0.8)), 0.0);
	vec3 glass = tint * (0.1 + 0.05 * haze);
	glass += tint * glow * (0.16 + 0.34 * under * under + 0.2 * haze * dome);
	glass += tint * 0.12 * pow(under, 3.0);
	glass *= 0.62 + 0.38 * smoothstep(-wide, -wide * 2.6, sd);
	// The window of the lab in the upper left.
	vec2 w = n - vec2(-0.4, -0.52);
	w = vec2(w.x * 0.8 - w.y * 0.6, w.x * 0.6 + w.y * 0.8);
	float window = smoothstep(0.26, 0.2, abs(w.x)) * smoothstep(0.13, 0.08, abs(w.y));
	window *= smoothstep(0.01, 0.035, abs(w.x));
	glass += vec3(0.9, 1.0, 0.97) * window * (0.14 + 0.22 * glow);
	vec3 col = mix(glass, max(col_ring, vec3(0.0)), setting);
	float all = body + (1.0 - body) * max(shade, halo);
	vec3 around = tint * halo / max(max(shade, halo), 0.001);
	COLOR = vec4(mix(around, col, body / max(all, 0.001)), all);
}
