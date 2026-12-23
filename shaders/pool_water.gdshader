shader_type spatial;
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx;
// Pool and hot tub water. Shape, slope and foam come from the GPU simulation in
// scripts/world/water_sim.gd; this adds fine ripples carried by the current,
// refraction, coloured depth, glowing lamps, reflections and foam.
#include "res://shaders/water/water_common.gdshaderinc"
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D water_surface : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D water_field : filter_linear, repeat_disable;
uniform vec4 water_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float water_live = 0.0;
uniform vec3 absorption = vec3(0.95, 0.15, 0.17);
uniform vec3 scatter : source_color = vec3(0.004, 0.15, 0.155);
uniform float scatter_density = 0.36;
uniform vec4 lamps[8];             // xyz, strength
uniform vec3 lamp_color : source_color = vec3(0.62, 1.0, 0.90);
uniform float ripple_scale = 0.62;
uniform float ripple_strength = 0.085;
uniform float refraction = 0.32;
uniform float foam_scale = 0.85;
uniform vec4 jets[6];              // x, z, radius, strength of rising bubbles
uniform float aeration = 0.0;
varying vec3 world;

vec2 basin(vec2 p) { return (p - water_rect.xy) / water_rect.zw; }

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += textureLod(water_surface, basin(world.xz), 0.0).r * water_live;
	world.y += textureLod(water_surface, basin(world.xz), 0.0).r * water_live;
}

void fragment() {
	vec2 p = world.xz;
	vec2 uv = basin(p);
	vec4 s = texture(water_surface, uv) * water_live;
	vec2 current = mix(vec2(0.0), texture(water_field, uv).gb * 2.0 - 1.0, water_live);
	float speed = length(current);

	// Two copies of each pattern drift with the current and swap before they stretch.
	// Staggered across the water, so the surface never pulses as one.
	float beat = TIME * 0.45 + 0.22 * sin(p.x * 0.55 + 0.8 * sin(p.y * 0.4)) + 0.18 * cos(p.y * 0.6 + p.x * 0.2);
	float a0 = fract(beat), a1 = fract(beat + 0.5);
	float swap = abs(a0 * 2.0 - 1.0);
	vec2 d0 = current * (a0 - 0.5) / 0.45, d1 = current * (a1 - 0.5) / 0.45;
	vec2 q0 = p - d0, q1 = p - d1 + 0.37;
	vec2 creep = vec2(TIME * 0.011, TIME * -0.007);
	vec2 r0 = texture(normal_tex, q0 * ripple_scale + creep).xy + texture(normal_tex, q0 * ripple_scale * 2.7 - creep * 2.0).xy - 1.0;
	vec2 r1 = texture(normal_tex, q1 * ripple_scale + creep).xy + texture(normal_tex, q1 * ripple_scale * 2.7 - creep * 2.0).xy - 1.0;
	vec2 fine = mix(r0, r1, swap) * ripple_strength * (0.55 + speed * 2.2 + s.a * 2.5);
	vec2 slope = s.gb + fine;
	vec3 up = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 n = FRONT_FACING ? up : -up;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float dither = hash_dither(FRAGCOORD.xy);

	// Bend the view through the surface, more where the water is deeper.
	vec3 straight = view_at(depth_tex, INV_PROJECTION_MATRIX, SCREEN_UV);
	float thick = clamp(distance(straight, VERTEX), 0.0, 3.0);
	vec3 bent = VERTEX - VIEW * thick + (VIEW_MATRIX * vec4(-slope.x, 0.0, -slope.y, 0.0)).xyz * thick * refraction * (FRONT_FACING ? 1.0 : -1.0);
	vec4 clip = PROJECTION_MATRIX * vec4(bent, 1.0);
	vec2 suv = clip.xy / clip.w * 0.5 + 0.5;
	vec3 behind = view_at(depth_tex, INV_PROJECTION_MATRIX, suv);
	if (behind.z > VERTEX.z || any(lessThan(suv, vec2(0.0))) || any(greaterThan(suv, vec2(1.0)))) {
		suv = SCREEN_UV;
		behind = straight;
	}
	vec3 bg = textureLod(screen_tex, suv, 0.0).rgb;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 look = normalize(world - eye);
	vec3 bounce = reflect(-VIEW, NORMAL);

	// Foam: the simulation says how much, the lace says where.
	vec3 l0 = texture(foam_tex, q0 * foam_scale).rgb, l1 = texture(foam_tex, q1 * foam_scale).rgb;
	vec3 lace = mix(l0, l1, swap);
	float small = mix(texture(foam_tex, q0 * foam_scale * 3.1).g, texture(foam_tex, q1 * foam_scale * 3.1).g, swap);
	float cover = clamp(s.a * 0.92, 0.0, 0.94);
	float wide = texture(foam_tex, q0 * 0.33).b * (1.0 - swap) + texture(foam_tex, q1 * 0.33).b * swap;
	float raft = smoothstep(0.42, 0.85, wide * 0.55 + lace.b * 0.25 + cover * 0.62);
	float foam = raft * smoothstep(1.0 - cover, 1.0 - cover * 0.50 + 0.16, lace.r * 0.74 + small * 0.26) * smoothstep(0.02, 0.22, cover);

	if (FRONT_FACING) {
		float d = min(distance(behind, VERTEX), 12.0);
		vec3 into = refract(look, up, 0.75);
		vec3 haze = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			if (lamps[i].w <= 0.0) continue;
			float near = distance(world + into * clamp(dot(lamps[i].xyz - world, into), 0.0, d), lamps[i].xyz);
			float g = lamp_haze(world, into, d, lamps[i].xyz) * lamps[i].w;
			haze += g * exp(-absorption * (near + 0.35));
		}
		haze *= lamp_color;
		float veil = 1.0 - exp(-scatter_density * d);
		vec3 body = bg * exp(-absorption * d) + scatter * veil * 0.55 + haze * 0.020;

		// Clouds of fine bubbles under the jets.
		if (aeration > 0.0) {
			float milk = 0.0;
			for (int i = 0; i < 6; i++) {
				vec2 j = (p - jets[i].xy) / max(jets[i].z, 0.01);
				milk += exp(-dot(j, j)) * jets[i].w;
			}
			float churn = mix(l0.b, l1.b, swap) * 0.45 + texture(foam_tex, p * 0.9 + vec2(TIME * 0.05, -TIME * 0.07)).b * 0.35 + mix(texture(foam_tex, q0 * 4.2).b, texture(foam_tex, q1 * 4.2).b, swap) * 0.30;
			milk = 1.0 - exp(-aeration * milk * smoothstep(0.18, 0.95, churn) * min(d, 1.0) * 3.0);
			body = mix(body, (scatter * 1.1 + haze * 0.075 + vec3(0.02, 0.035, 0.035)) * (0.75 + small * 0.9), milk * 0.80);
		}
		float fresnel = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);
		vec4 mirror = trace_reflection(screen_tex, depth_tex, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, VERTEX, bounce, dither, 26.0);
		body = mix(body, mirror.rgb, fresnel * mirror.a);
		// Foam glows from the lamps below it and thickens to white where it piles up.
		vec3 froth = vec3(0.62, 0.86, 0.85) * (0.30 + 0.45 * cover) + haze * 0.045;
		froth *= 0.70 + 0.45 * lace.r + 0.25 * small;
		ALBEDO = vec3(0.80, 0.88, 0.88) * foam * 0.45;
		EMISSION = body * (1.0 - fresnel * (1.0 - mirror.a)) * (1.0 - foam * 0.90) + froth * foam * 0.90;
		SPECULAR = mix(0.5, 0.08, mirror.a) * (1.0 - foam * 0.6);
		ROUGHNESS = mix(0.05 + clamp(-VERTEX.z * 0.004, 0.0, 0.10), 0.75, foam);
	} else {
		// From below: outside Snell's window the surface is a mirror of the pool itself.
		float window = smoothstep(0.62, 0.70, ndv);
		vec4 mirror = trace_reflection(screen_tex, depth_tex, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, VERTEX, bounce, dither, 9.0);
		vec3 deep = scatter * 1.1 + vec3(0.02, 0.11, 0.11) * (0.6 + 0.5 * lace.b);
		vec3 inside = mix(deep, mirror.rgb * vec3(0.55, 0.92, 0.90), mirror.a * 0.9);
		ALBEDO = vec3(0.0);
		EMISSION = mix(inside, bg * vec3(0.80, 1.0, 1.0), window) * (1.0 - foam * 0.35) + (deep + vec3(0.05, 0.10, 0.10)) * foam * 0.6;
		ROUGHNESS = 0.12;
		SPECULAR = 0.5;
	}
}
