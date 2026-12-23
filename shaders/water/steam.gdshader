shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, blend_mix, shadows_disabled, fog_disabled;
// Steam and spray mist marched through a small box, so you can walk through it
// or sit inside it. Drawn on the back faces and stopped by the scene's depth.
#include "res://shaders/water/water_common.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform vec3 half_size = vec3(1.8, 1.3, 1.8);
uniform float radius = 1.0;             // of the water it rises from
uniform float stretch = 1.0;            // widens along z
uniform float density = 1.0;
uniform float rise = 0.22;
uniform float scale = 0.34;
uniform float fade_height = 1.6;
uniform float soft_base = 0.07;         // how gradually it appears above its source
uniform vec2 drift = vec2(0.10, 0.05);
uniform vec3 glow_color : source_color = vec3(0.45, 0.95, 0.85);
uniform float glow = 0.5;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.72, 0.42);
uniform vec3 lamp_side = vec3(-0.6, 0.1, -0.7);
uniform vec3 sky_color : source_color = vec3(0.34, 0.42, 0.62);
varying vec3 local;

void vertex() { local = VERTEX; }

float steam(vec3 p) {
	float h = (p.y + half_size.y) ;
	float up = clamp(h / fade_height, 0.0, 1.0);
	// Wisps gather towards the middle as they rise, then lean with the breeze.
	vec2 c = p.xz - drift * h * h;
	c.y /= stretch;
	float r = length(c) / radius;
	float shape = smoothstep(1.12, 0.35, r + up * 0.30) * (1.0 - up) * smoothstep(0.0, soft_base, h);
	if (shape <= 0.001) return 0.0;
	float a = up * 1.3 + TIME * 0.05;
	mat2 turn = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	vec3 q = vec3(turn * c, h - TIME * rise).xzy * scale;
	q.xz += (textureLod(noise_tex, q * 0.6 + vec3(0.0, TIME * 0.012, 0.3), 0.0).rg - 0.5) * 0.30;
	float n = textureLod(noise_tex, q * vec3(1.0, 0.62, 1.0), 0.0).r * 0.72 + textureLod(noise_tex, q * vec3(2.6, 1.7, 2.6) - vec3(0.0, TIME * 0.05, 0.0), 0.0).g * 0.38;
	return shape * smoothstep(0.42 + up * 0.14, 0.88, n);
}

void fragment() {
	mat4 to_local = inverse(MODEL_MATRIX);
	vec3 eye = (to_local * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 dir = normalize(local - eye);
	vec3 inv = 1.0 / (abs(dir) + 1e-5) * sign(dir + 1e-6);
	vec3 a = (-half_size - eye) * inv, b = (half_size - eye) * inv;
	vec3 lo = min(a, b), hi = max(a, b);
	float start = max(max(lo.x, max(lo.y, lo.z)), 0.0);
	float stop = min(hi.x, min(hi.y, hi.z));
	vec3 scene = view_at(depth_tex, INV_PROJECTION_MATRIX, SCREEN_UV);
	stop = min(stop, length(scene));
	if (stop <= start) discard;
	// March only the part of the ray near the column of steam.
	vec2 wide = vec2(1.0, 1.0 / stretch) / (radius * 1.12);
	vec2 mid = drift * half_size.y * half_size.y * 1.4;
	vec2 o = (eye.xz - mid) * wide, v = dir.xz * wide;
	float reach = 1.0 + length(mid) * 0.9 / radius;
	float qa = dot(v, v), qb = dot(o, v), qc = dot(o, o) - reach * reach;
	float disc = qb * qb - qa * qc;
	if (disc <= 0.0) discard;
	start = max(start, (-qb - sqrt(disc)) / qa);
	stop = min(stop, (-qb + sqrt(disc)) / qa);
	if (stop <= start) discard;
	int steps = water_quality > 2.5 ? 40 : (water_quality > 1.5 ? 26 : 12);
	float pace = (stop - start) / float(steps);
	float t = start + pace * hash_dither(FRAGCOORD.xy);
	vec3 sum = vec3(0.0);
	float clear = 1.0;
	for (int i = 0; i < steps; i++) {
		vec3 p = eye + dir * t;
		float d = steam(p) * density * smoothstep(0.0, 0.45, t);
		if (d > 0.002) {
			float h = (p.y + half_size.y) / fade_height;
			// Thinner towards a light means brighter: one cheap sample gives the wisps form.
			float lit = clamp(1.15 - steam(p + lamp_side * 0.22) * 1.3, 0.15, 1.15);
			vec3 light = sky_color * 0.42 + lamp_color * lit * 0.50 + glow_color * glow * exp(-h * 3.4);
			float keep = exp(-d * pace);
			sum += clear * (1.0 - keep) * light;
			clear *= keep;
			if (clear < 0.03) break;
		}
		t += pace;
	}
	float alpha = 1.0 - clear;
	if (alpha < 0.002) discard;
	ALBEDO = sum / alpha;
	ALPHA = alpha;
}
