shader_type spatial;
// Wood on fire: bark at the cool ends, cracked charcoal in the middle, ash on
// top. Embers brighten wherever the simulation brings them air.
#include "res://shaders/fire/fire_common.gdshaderinc"
uniform sampler2D char_mask : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D char_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float coal = 0.0;
uniform float ember_energy = 3.4;
uniform float ashen = 0.0;             // coals: how far they have burnt down to grey ash
uniform float ashen_edge = 0.0;        // the same, growing towards the edge of a round pit
uniform float firelit = 0.45;           // how much of the flames' own light it catches
varying vec3 world;
varying vec3 world_normal;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; world_normal = MODEL_NORMAL_MATRIX * NORMAL; }

void fragment() {
	bool cap = COLOR.r > 0.5;
	vec2 uv = cap ? UV * 3.4 : UV;
	vec4 c = texture(char_mask, uv);
	vec3 wn = normalize(world_normal);
	vec4 s = textureLod(wood_tex, fire_at(world - wn * 0.016), 0.0);
	s = mix(vec4(0.55, 0.4, 0.35, 1.0), s / max(s.a, 0.08), fire_live);
	vec4 f = textureLod(fire_tex, fire_at(world + wn * 0.030), 0.0);
	float heat = s.r, air = s.b;
	vec3 n = textureLod(noise_tex, world * 2.6 + vec3(0.0, -TIME * 0.05, 0.0), 0.0).rgb;
	float shiver = textureLod(noise_tex, world * vec3(5.5) + vec3(TIME * 0.35, -TIME * 0.55, 0.0), 0.0).g;

	float grey = coal * clamp(ashen + ashen_edge * smoothstep(0.10, 0.30, length(fire_at(world).xz - 0.5)), 0.0, 1.0);
	float raw = (1.0 - coal) * smoothstep(0.35, 0.95, COLOR.b + (c.g - 0.5) * 0.5 + (n.r - 0.5) * 0.5 - max(heat - 0.30, 0.0) * 1.4);
	float ash = smoothstep(0.56, 1.02, c.a + 0.30 * (wn.y - 0.6) + 0.45 * (n.g - 0.5)) * (1.0 - raw) * smoothstep(0.05, 0.4, c.r);
	vec3 bark = texture(bark_diff, UV * vec2(1.0, 0.7)).rgb * vec3(0.62, 0.50, 0.40);
	if (cap) { float ring = length(UV) * 210.0 + n.b * 5.0; bark = mix(vec3(0.20, 0.12, 0.06), vec3(0.34, 0.21, 0.11), 0.5 + 0.5 * sin(ring)); }
	vec3 burnt = mix(vec3(0.010, 0.009, 0.009), vec3(0.030, 0.027, 0.026), c.b);
	ALBEDO = mix(mix(burnt, vec3(0.17, 0.16, 0.155) * (0.5 + 0.8 * c.b), ash * 0.6), bark, raw);
	// Ash settles on top; embers show through where it has cracked or fallen away
	float veil = grey * smoothstep(0.12, 0.62, c.a * 0.7 + 0.45 * (n.g - 0.3) + 0.35 * wn.y);
	ALBEDO = mix(ALBEDO, vec3(0.27, 0.255, 0.24) * (0.55 + 0.7 * c.b), veil);
	if (coal > 0.5) {
		// Charcoal breaks in flat faces
		vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		NORMAL = dot(face, VIEW) < 0.0 ? -face : face;
		wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	}
	NORMAL_MAP = mix(texture(char_nor, uv).rgb, texture(bark_nor, UV * vec2(1.0, 0.7)).rgb, raw);
	NORMAL_MAP_DEPTH = mix(1.5, 1.2, raw);
	ROUGHNESS = mix(0.72, 0.95, ash);
	SPECULAR = 0.35;

	// Heat shows first in the cracks, then whole plates catch, then the edges
	float crack = (1.0 - smoothstep(0.02, 0.24 + 0.24 * n.r, c.r)) * mix(0.66, 1.08, smoothstep(0.35, 0.60, n.b * 0.6 + shiver * 0.4));
	float fed = clamp(air * (0.55 + 0.9 * shiver), 0.0, 1.4);
	float hot = smoothstep(0.10, 0.60, heat);
	float deep = hot * (0.80 + 0.50 * fed) + coal * 0.16 * (n.r + shiver - 0.8);
	float plate = smoothstep(0.60, 1.05, fed + hot * (0.42 + 0.30 * coal) + (c.g - 0.5) * 0.75 + (n.b - 0.5) * 0.6);
	float glow = max(deep * mix(0.25 + 0.42 * coal, 1.10, crack), plate * (0.52 + 0.45 * fed) * (0.72 + 0.4 * c.b));
	glow *= mix(1.0, 0.55, ash * (1.0 - crack)) * (1.0 - raw * (1.0 - 0.6 * crack * smoothstep(0.3, 0.6, heat)));
	if (cap) glow *= 0.62;
	// Coals crust over on top and stay bright where they face each other
	glow *= mix(1.0, mix(1.12, 0.62, smoothstep(-0.3, 0.9, wn.y)) * (0.72 + 0.5 * COLOR.g), coal);
	// Thin burning fronts creep across the char
	float front = abs(fract(n.r * 3.0 + c.a * 0.5 - TIME * 0.045) - 0.5);
	glow = max(glow, (1.0 - smoothstep(0.0, 0.022, front)) * smoothstep(0.34, 0.55, heat) * (0.45 + 0.55 * fed) * (1.0 - raw));
	// Embers breathe in slow patches under the ash
	float alive = smoothstep(0.38, 0.62, n.r * 0.55 + shiver * 0.45);
	glow *= mix(1.0, mix(0.45, 1.25, alive) * mix(1.0, 0.45, veil * (1.0 - crack)), grey);
	EMISSION = incandescent(glow) * smoothstep(0.24, 0.50, glow) * ember_energy;
	EMISSION += ALBEDO * vec3(1.0, 0.36, 0.10) * min(f.a, 2.0) * firelit * mix(0.4, 1.6, c.b);
}
