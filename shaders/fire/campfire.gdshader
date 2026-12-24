shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, blend_add, shadows_disabled, fog_disabled;
// A small open fire marched through a box. Much cheaper than the hearth's
// simulation: tongues of flame are cut from rising noise, narrowing with height.
#include "res://shaders/water/water_common.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform vec3 half_size = vec3(0.62, 0.75, 0.62);
uniform float radius = 0.47;
uniform float energy = 5.5;
uniform float surge = 1.0;     // set by campfire.gd: taller and wilder in a gust
uniform vec2 lean = vec2(0.0);
varying vec3 local;

void vertex() { local = VERTEX; }

vec2 fire(vec3 p) {
	float h = (p.y + half_size.y) / (2.0 * half_size.y);
	if (h <= 0.0 || h >= 1.0) return vec2(0.0);
	vec3 q = vec3(p.x, p.y - TIME * 1.55, p.z);
	vec3 warp = textureLod(noise_tex, q * vec3(0.9, 0.55, 0.9) + vec3(0.0, 0.0, TIME * 0.05), 0.0).rgb - 0.5;
	vec2 c = p.xz - lean * h * h + warp.xy * (0.10 + 0.52 * h);
	float n = textureLod(noise_tex, q * vec3(1.9, 0.72, 1.9) + warp * 0.35, 0.0).r * 0.65 + textureLod(noise_tex, q * vec3(4.1, 1.5, 4.1), 0.0).g * 0.35;
	// Separate tongues: the fire's height differs from place to place and moment to moment.
	float tall = textureLod(noise_tex, vec3(c * 0.95, TIME * 0.22), 0.0).b;
	float top = (0.62 + 1.25 * tall) * surge;
	float r = length(c) / radius;
	// Strongest in the middle; now and then the edge catches too
	float brush = smoothstep(0.62, 0.78, textureLod(noise_tex, vec3(normalize(c + 1e-4) * 0.32, TIME * 0.10), 0.0).g);
	r *= 1.35 - 0.5 * brush;
	top *= 1.0 - 0.72 * smoothstep(0.05, 0.85, r);
	float body = (1.0 - smoothstep(0.35, 1.05, r + h * 0.38 / max(top, 0.1))) * (1.0 - smoothstep(top * 0.45, top, h));
	float d = smoothstep(0.34, 0.66, body * 1.05 + (n - 0.5) * 1.75 - 0.06) * smoothstep(0.0, 0.06, h) * smoothstep(0.02, 0.30, body);
	return vec2(d, clamp(d * (1.10 - h * 1.05), 0.0, 1.0));
}

void fragment() {
	mat4 to_local = inverse(MODEL_MATRIX);
	vec3 eye = (to_local * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 dir = normalize(local - eye);
	vec3 inv = 1.0 / (abs(dir) + 1e-5) * sign(dir + 1e-6);
	vec3 a = (-half_size - eye) * inv, b = (half_size - eye) * inv;
	vec3 lo = min(a, b), hi = max(a, b);
	float start = max(max(lo.x, max(lo.y, lo.z)), 0.0);
	float stop = min(min(hi.x, min(hi.y, hi.z)), length(view_at(depth_tex, INV_PROJECTION_MATRIX, SCREEN_UV)));
	if (stop <= start) discard;
	int steps = water_quality > 1.5 ? 28 : (water_quality > 0.5 ? 18 : 12);
	float pace = (stop - start) / float(steps);
	float t = start + pace * hash_dither(FRAGCOORD.xy);
	vec3 sum = vec3(0.0);
	float thick = 0.0;
	for (int i = 0; i < steps; i++) {
		vec2 f = fire(eye + dir * t);
		if (f.x > 0.001) {
			vec3 tint = mix(vec3(0.80, 0.045, 0.002), vec3(1.0, 0.17, 0.010), smoothstep(0.1, 0.55, f.y));
			tint = mix(tint, vec3(1.0, 0.38, 0.05), smoothstep(0.55, 1.0, f.y));
			sum += tint * f.x * pace;
			thick += f.x * pace;
		}
		t += pace;
	}
	if (thick < 0.0005) discard;
	// The colour is the mean of what the ray met, so thick flame glows without bleaching.
	ALBEDO = sum / thick * (1.0 - exp(-thick * energy)) * 1.35;
}
