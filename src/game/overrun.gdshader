shader_type canvas_item;
// The ending: the colony leaves the last dish and runs over the bench and the readouts.
// Drawn above everything, clear inside the dish.

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 col_myc : source_color = vec3(0.2, 0.95, 0.65);
uniform vec3 col_hot : source_color = vec3(0.95, 1.0, 0.9);
uniform vec3 col_deep : source_color = vec3(0.04, 0.3, 0.27);
uniform vec2 area = vec2(1920.0, 1080.0);
uniform vec2 dish_at = vec2(960.0, 540.0);
uniform float dish_radius = 480.0;
uniform float progress = 0.0;
uniform float time = 0.0;

float ridge(vec2 at) {
	return 1.0 - abs(texture(noise_tex, at).r * 2.0 - 1.0);
}

void fragment() {
	vec2 at = UV * area;
	vec2 p = (at - dish_at) / dish_radius;
	float r = length(p);
	vec2 uv = at / 1500.0;
	float bend = texture(noise_tex, uv * 1.4).r;
	vec2 warped = uv + (bend - 0.5) * 0.09;
	float arms = texture(noise_tex, warped * 1.1 + 0.4).r;
	float fine = texture(noise_tex, warped * 7.0).r;
	float reach = 0.92 + progress * 2.9 + (arms - 0.5) * 1.5 * min(progress * 4.0, 1.0);
	float edge = reach - r + (fine - 0.5) * 0.1;
	float body = smoothstep(0.0, 0.035, edge) * smoothstep(0.985, 1.0, r);
	float vein = pow(ridge(warped * 1.6), 9.0) + 0.55 * pow(ridge(warped * 3.7 + 0.2), 11.0);
	float hair = pow(ridge(warped * 9.0 + 0.7), 5.0);
	float old = smoothstep(0.0, 0.8, edge);
	vec3 col = mix(col_myc * 0.7, col_deep * 0.55, old);
	col *= 0.55 + 0.5 * fine + 0.3 * hair;
	float pulse = 0.75 + 0.35 * sin(r * 9.0 - time * 3.0);
	col += mix(col_myc, col_hot, 0.55) * vein * pulse * 0.95;
	col += col_hot * exp(-edge * edge * 900.0) * 0.8;
	float shadow = smoothstep(-0.1, 0.0, edge) * smoothstep(1.0, 1.02, r) * 0.5;
	COLOR = vec4(col, max(body, shadow * (1.0 - body)));
	COLOR.rgb *= body / max(COLOR.a, 0.001);
}
