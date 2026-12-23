shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, blend_mix, shadows_disabled, fog_disabled;
// Marches through the simulated fire: glowing soot, blue gas burning close to
// the wood, smoke lit by the flames under it, and hot air bending what is behind.
#include "res://shaders/water/water_common.gdshaderinc"
#include "res://shaders/fire/fire_common.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform vec3 half_size = vec3(0.6, 0.85, 0.8);
uniform float brightness = 15.0;
uniform float smoke_density = 9.0;
uniform float shimmer = 0.012;
uniform float fire_quality = 2.0;
uniform float open_edges = 0.0;         // 1: outdoors, where the box must not show
varying vec3 local;

void vertex() { local = VERTEX; }

void fragment() {
	if (fire_live < 0.5) discard;
	mat4 to_local = inverse(MODEL_MATRIX);
	vec3 eye = (to_local * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz, dir = normalize(local - eye);
	vec3 inv = 1.0 / (abs(dir) + 1e-5) * sign(dir + 1e-6);
	vec3 a = (-half_size - eye) * inv, b = (half_size - eye) * inv, lo = min(a, b), hi = max(a, b);
	float start = max(max(lo.x, max(lo.y, lo.z)), 0.02);
	float stop = min(min(hi.x, min(hi.y, hi.z)), length(view_at(depth_tex, INV_PROJECTION_MATRIX, SCREEN_UV)));
	if (stop <= start) discard;
	int steps = int(mix(34.0, 84.0, clamp(fire_quality / 3.0, 0.0, 1.0)));
	float even = (stop - start) / float(steps), pace = even * 0.7, t = start + pace * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec3 sum = vec3(0.0); vec2 bend = vec2(0.0); float clear = 1.0;
	for (int i = 0; i < steps * 5 / 4; i++) {
		if (t > stop) break;
		vec3 p = eye + dir * t, uvw = (p + half_size) / (2.0 * half_size);
		// Curls finer than the grid, carried up at the speed of the gas
		vec3 n1 = textureLod(noise_tex, p * vec3(1.3, 0.75, 1.3) - vec3(0.0, TIME * 1.15, 0.0), 0.0).rgb - 0.5;
		vec3 n2 = textureLod(noise_tex, p * vec3(3.4, 1.7, 3.4) - vec3(0.13, TIME * 2.7, 0.4), 0.0).rgb - 0.5;
		vec4 s = textureLod(fire_tex, uvw + (n1 * 0.050 + n2 * 0.026) * smoothstep(0.05, 0.4, uvw.y), 0.0);
		if (open_edges > 0.5) {
			vec3 e = min(uvw, 1.0 - uvw);
			s *= smoothstep(0.0, 0.16, min(e.x, e.z)) * smoothstep(0.0, 0.22, 1.0 - uvw.y);
		}
		// Short steps through the fire, long ones through clear air
		pace = s.r + s.g > 0.03 ? even * 0.7 : even * 1.7;
		float heat = max(s.r + (n2.r * 0.30 + n1.g * 0.20) * smoothstep(0.05, 0.35, s.r), 0.0);
		float flame = smoothstep(0.44, 0.80, heat);
		float smoke = s.g * smoke_density * (0.55 + 1.3 * smoothstep(-0.22, 0.25, n1.b + n2.g * 0.6));
		float haze = flame * 3.0 + smoke;
		vec3 light = incandescent(heat) * flame * brightness * (0.8 + 3.0 * smoothstep(0.66, 1.0, heat)) + vec3(0.015, 0.05, 0.16) * min(s.b * 0.5, 1.0) * (1.0 - flame) * 1.1 * smoothstep(0.45, 0.15, uvw.y);
		light += smoke * (vec3(1.0, 0.34, 0.09) * min(s.a, 1.0) * 0.11 + vec3(0.026, 0.025, 0.027));
		float keep = exp(-haze * pace);
		sum += clear * light * pace * (1.0 - 0.5 * haze * pace);
		bend += clear * (n2.rg + n1.gb) * s.r * pace;
		clear *= keep;
		if (clear < 0.02) break;
		t += pace;
	}
	vec3 behind = textureLod(screen_tex, SCREEN_UV + bend * shimmer / max(start, 0.6) * 4.0, 0.0).rgb;
	ALBEDO = behind * clear + sum;
	ALPHA = smoothstep(0.0, 0.012, max(sum.r, max(1.0 - clear, length(bend) * 0.4)));
}
