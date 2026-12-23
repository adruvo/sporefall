shader_type canvas_item;
// The eyepiece the mutation web is seen through: a turned metal rim with its shadow on the
// bench, and behind the glass a thin slice of agar in which sleeping threads of the colony lie.

uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;
// Radius of the glass and width of the rim, in pixels, and half of the whole quad.
uniform float radius = 500.0;
uniform float rim = 24.0;
uniform float reach = 560.0;
uniform vec3 agar : source_color = vec3(0.03, 0.09, 0.09);
uniform vec3 life : source_color = vec3(0.1, 0.85, 0.65);
uniform vec3 light : source_color = vec3(1.0, 0.93, 0.8);
uniform vec3 metal : source_color = vec3(0.45, 0.5, 0.5);
// Slow drift of what swims out of focus.
uniform float phase = 0.0;

float grain(vec2 at) {
	return texture(grain_tex, at).r;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * reach;
	float far = length(p);
	vec2 out_dir = p / max(far, 1.0);
	float soft = 1.0;
	// Shadow on what lies behind.
	float fall = length(p - vec2(12.0, 22.0)) - radius - rim;
	float shade = 0.6 * smoothstep(26.0, -8.0, fall);

	// The slice: cloudy, brighter where the lamp of the microscope shines through it.
	vec2 q = p / 1000.0;
	float cloud = grain(q * 0.7 + phase * 0.01);
	vec2 bend = (vec2(grain(q * 1.3 + 0.2), grain(q * 1.3 + 0.7)) - 0.5) * 0.22;
	float vein_a = abs(grain((q + bend) * 0.9 + 0.31) - 0.5);
	float vein_b = abs(grain((q + bend * 1.6) * 2.1 + 0.83) - 0.5);
	float threads = smoothstep(0.034, 0.0, vein_a) * 0.8 + smoothstep(0.03, 0.0, vein_b) * 0.35;
	float share = far / radius;
	float lamp = exp(-dot(p - vec2(-0.12, -0.16) * radius, p - vec2(-0.12, -0.16) * radius)
			/ (radius * radius * 0.42));
	vec3 col = agar * (0.55 + 0.7 * cloud) + life * 0.05 * lamp;
	col += life * threads * (0.05 + 0.1 * lamp) * smoothstep(1.02, 0.6, share);
	// Bubbles and dust out of focus.
	float dust = smoothstep(0.73, 0.8, grain(q * 5.0 + vec2(phase * 0.02, 0.0)));
	col += life * dust * 0.035;
	col *= 1.0 - 0.72 * smoothstep(0.55, 1.0, share);
	// Thick glass gathers light along its lower right, the window shows in its upper left.
	float edge = smoothstep(0.93, 1.0, share);
	col += light * edge * 0.16 * max(dot(out_dir, vec2(0.6, 0.78)), 0.0);
	float arc = smoothstep(0.012, 0.0, abs(share - 0.945)) * smoothstep(0.72, 0.95, dot(out_dir, vec2(-0.66, -0.75)));
	col += light * arc * 0.22;

	// The rim: two rounded steps of turned metal.
	float along = (far - radius) / rim;
	if (along > 0.0) {
		float tier = fract(along * 1.999);
		float slope = (tier - 0.5) * 1.7;
		float lit = dot(out_dir * slope, vec2(-0.55, -0.83));
		float turned = grain(vec2(far / 7.0, 0.13)) - 0.5;
		float worn = grain(p / 170.0);
		vec3 steel = metal * (0.4 + 0.55 * lit + 0.22 * turned + 0.3 * (worn - 0.5));
		steel += light * pow(max(lit, 0.0), 6.0) * 1.6;
		steel *= 0.35 + 0.65 * smoothstep(0.0, 0.16, tier) * smoothstep(1.0, 0.86, tier);
		steel += life * 0.07 * max(-lit, 0.0);
		col = mix(col, max(steel, vec3(0.0)), smoothstep(0.0, 0.06, along));
	}
	float body = smoothstep(radius + rim + soft, radius + rim - soft, far);
	float all = body + shade * (1.0 - body);
	COLOR = vec4(col * body / max(all, 0.001), all);
}
