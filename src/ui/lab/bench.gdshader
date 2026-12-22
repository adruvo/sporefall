shader_type canvas_item;
// The bench the dish stands on: brushed slate under a lab lamp, a drafting ring cut into it
// around the dish, and a room that falls away into the dark. Still, so it costs little.

uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 col_room : source_color = vec3(0.07, 0.25, 0.24);
uniform vec3 col_glass : source_color = vec3(0.55, 0.85, 0.85);
uniform vec3 col_glow : source_color = vec3(0.12, 0.88, 0.69);
uniform vec2 area = vec2(1920.0, 1080.0);
uniform vec2 dish_at = vec2(960.0, 540.0);
uniform float dish_radius = 480.0;
uniform float glow = 0.0;

void fragment() {
	vec2 at = UV * area;
	vec2 p = (at - dish_at) / dish_radius;
	float r = length(p);
	float brushed = texture(grain_tex, at / vec2(900.0, 60.0)).r;
	float stone = texture(grain_tex, at / 420.0 + vec2(0.3, 0.7)).r;
	float fleck = texture(grain_tex, at / 90.0).r;
	// Light pool of the lamp over the dish, a little to the upper left.
	vec2 lamp = p - vec2(-0.45, -0.55);
	float pool = exp(-dot(lamp, lamp) * 0.42);
	vec3 col = col_room * (0.24 + 0.95 * pool);
	col *= 0.72 + 0.34 * stone + 0.3 * (brushed - 0.5);
	col += col_glass * smoothstep(0.7, 0.86, fleck) * 0.016 * (0.4 + pool);
	// Seams of the bench plates.
	vec2 seam = abs(fract((at - dish_at) / 760.0 + 0.5) - 0.5) * 760.0;
	float gap = min(seam.x, seam.y);
	col *= 1.0 - 0.55 * smoothstep(3.0, 0.5, gap);
	col += col_glass * smoothstep(2.0, 0.0, abs(gap - 4.0)) * 0.018 * pool;
	// The drafting ring with its scale.
	float angle = atan(p.y, p.x) / TAU + 0.5;
	float ring = smoothstep(0.004, 0.0, abs(r - 1.16)) + smoothstep(0.003, 0.0, abs(r - 1.27)) * 0.6;
	float tick = abs(fract(angle * 120.0) - 0.5) * 2.0;
	float major = step(0.98, abs(fract(angle * 12.0 + 0.5 / 120.0 * 12.0) - 0.5) * 2.0);
	float reach = mix(1.19, 1.235, major);
	ring += smoothstep(0.93, 0.98, tick) * step(1.165, r) * step(r, reach) * 0.8;
	col += col_glass * ring * 0.085 * (0.35 + pool);
	// The colony lights up the bench around the glass.
	float spill = exp(-max(r - 1.0, 0.0) * 3.4);
	col += col_glow * spill * (0.035 + 0.17 * glow);
	// Contact shadow, away from the lamp.
	float under = smoothstep(1.2, 0.98, length(p - vec2(0.05, 0.075)));
	col *= 1.0 - 0.72 * under;
	vec2 edge = UV - 0.5;
	col *= 1.0 - 0.62 * smoothstep(0.36, 0.8, length(edge * vec2(1.0, 0.9)));
	COLOR = vec4(col, 1.0);
}
