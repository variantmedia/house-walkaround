shader_type spatial;
render_mode specular_disabled;
// Skin for Balanced and High, after skin.gdshader. The colour and pores come from sheets taken from photographs, small
// relief fades in as you come close, light spreads further in red than in green or blue, and the shine is soft and
// broken by the pores: skin is never glossy, except on the lips and at the rims of the eyes.
#include "res://shaders/person/person.gdshaderinc"
#include "res://shaders/person/touch.gdshaderinc"
#include "res://shaders/person/fine_light.gdshaderinc"
uniform sampler2D skin_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic; // r how open to light, g rough, b thin
uniform sampler2D fine_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable; // what only shows close to
uniform vec3 tone : source_color = vec3(1.0, 0.985, 0.955);
uniform float scatter = 0.34;
uniform float fineness = 29.0;  // times it repeats over the sheet
uniform float fine_relief = 0.70;
uniform float relief = 1.0;
uniform float gloss = 1.0;
instance uniform float flush = 0.0;   // warmed by the fire or by running
instance uniform float chill = 0.0;
varying vec2 rest;
varying float open;

void vertex() {
	rest = UV2;
	VERTEX = give_way(VERTEX, MODEL_MATRIX);
}

void fragment() {
	if (!IN_SHADOW_PASS && faded(FRAGCOORD.xy)) {
		discard;
	}
	vec3 c = texture(skin_tex, UV).rgb * tone;
	vec3 orm = texture(orm_tex, UV).rgb;
	float cheek = exp(-pow((abs(rest.x) - 0.040) / 0.017, 2.0) - pow((rest.y - 1.556) / 0.020, 2.0)) + exp(-pow(rest.x / 0.012, 2.0) - pow((rest.y - 1.553) / 0.012, 2.0)) * 0.35;
	cheek = min(cheek, 1.0) * step(1.4, rest.y);
	c = mix(c, c * vec3(1.05, 0.78, 0.74), cheek * flush * 0.5);
	c = mix(c, c * vec3(0.93, 0.97, 1.03), chill * 0.5);
	float wet = wetness(rest);
	ALBEDO = c * mix(1.0, 0.90, wet);
	vec2 n = texture(normal_tex, UV).rg;
	float close_ = smoothstep(1.7, 0.7, -VERTEX.z * abs(1.0 / PROJECTION_MATRIX[1][1]) * 2.6);
	float grain = 0.0;
	if (close_ > 0.0) {
		float bare = smoothstep(0.42, 0.52, orm.g) * COLOR.r;
		vec2 m = texture(fine_tex, UV * fineness).rg - 0.5;
		n += m * fine_relief * close_ * bare;
		grain = (m.x + m.y) * close_ * bare;
	}
	NORMAL_MAP = vec3(n, 1.0);
	NORMAL_MAP_DEPTH = relief;
	ROUGHNESS = clamp(orm.g - wet * 0.26 + grain * 0.14, 0.18, 1.0);
	SPECULAR = 0.35;
	SSS_STRENGTH = scatter;
	// Shadowed under the collar and in the cuffs.
	open = orm.r * mix(1.0, mix(0.25, 1.0, smoothstep(1.375, 1.435, rest.y)), COLOR.r);
	AO = open;
	AO_LIGHT_AFFECT = 0.30;
	BACKLIGHT = vec3(0.26, 0.075, 0.045) * smoothstep(0.55, 1.0, orm.b) * 0.36;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float nv = max(dot(NORMAL, VIEW), 0.02);
	vec3 h = normalize(LIGHT + VIEW);
	float nh = max(dot(NORMAL, h), 0.0);
	vec3 lit = eased(LIGHT_COLOR) * ATTENUATION;
	// Red light travels furthest inside skin, so the edge of a shadow is warm.
	vec3 round_ = vec3(0.22, 0.13, 0.095);
	vec3 soft = clamp((vec3(nl) + round_) / ((1.0 + round_) * (1.0 + round_)), 0.0, 1.0);
	// Through ears and nostrils against the light.
	vec3 through = BACKLIGHT * pow(clamp(dot(-LIGHT, normalize(VIEW + NORMAL * 0.4)) * 0.5 + 0.5, 0.0, 1.0), 2.0) * (1.0 - max(nl, 0.0));
	DIFFUSE_LIGHT += lit * (soft / PI + through);
	if (nl > 0.0) {
		float f = 0.028 + 0.26 * pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0);
		float s = shine(nh, nl, nv, min(ROUGHNESS * 1.12, 1.0)) * 0.80 + shine(nh, nl, nv, ROUGHNESS * 0.66) * 0.20;
		// Down: only seen at the very edge, where many hairs line up.
		float down = pow(max(1.0 - nv, 0.0), 4.0) * 0.040;
		SPECULAR_LIGHT += lit * nl * (s * f * gloss + down) * SPECULAR_AMOUNT * mix(0.30, 1.0, open);
	}
}
