shader_type spatial;
render_mode specular_disabled;
// Skin: painted colour and pores, light that spreads under the surface and turns red where it falls off, an oily
// sheen under a softer one, fine down that catches light at the edge, and a glow through ears and fingers.
#include "res://shaders/person/person.gdshaderinc"
#include "res://shaders/person/touch.gdshaderinc"
uniform sampler2D skin_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic; // r how open to light, g rough, b thin
uniform sampler2D fine_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable; // what only shows close to
uniform float scatter = 0.30;
uniform float fineness = 29.0;  // times it repeats over the sheet
uniform float fine_relief = 0.55;
uniform float relief = 1.0;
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
	vec3 c = texture(skin_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	float cheek = exp(-pow((abs(rest.x) - 0.040) / 0.017, 2.0) - pow((rest.y - 1.556) / 0.020, 2.0)) + exp(-pow(rest.x / 0.012, 2.0) - pow((rest.y - 1.553) / 0.012, 2.0)) * 0.35;
	cheek = min(cheek, 1.0) * step(1.4, rest.y);
	c = mix(c, c * vec3(1.06, 0.76, 0.72), cheek * flush * 0.5);
	c = mix(c, c * vec3(0.93, 0.97, 1.03), chill * 0.5);
	float wet = wetness(rest);
	ALBEDO = c * 0.90 * mix(1.0, 0.90, wet);
	// Close to, the skin between the pores comes up. Lips have their own creases.
	vec2 n = texture(normal_tex, UV).rg;
	float close_ = smoothstep(1.9, 0.9, -VERTEX.z);
	float grain = 0.0;
	if (close_ > 0.0) {
		float bare = smoothstep(0.42, 0.52, orm.g) * COLOR.r;
		vec2 m = texture(fine_tex, UV * fineness).rg - 0.5;
		n += m * fine_relief * close_ * bare;
		grain = (m.x + m.y) * close_ * bare;
	}
	NORMAL_MAP = vec3(n, 1.0);
	NORMAL_MAP_DEPTH = relief;
	ROUGHNESS = clamp(orm.g - wet * 0.26 + grain * 0.12, 0.16, 1.0);
	SPECULAR = 0.35;
	SSS_STRENGTH = scatter;
	// Shadowed under the collar and in the cuffs.
	open = orm.r * mix(1.0, mix(0.25, 1.0, smoothstep(1.375, 1.435, rest.y)), COLOR.r);
	AO = open;
	AO_LIGHT_AFFECT = 0.35;
	BACKLIGHT = vec3(0.26, 0.075, 0.045) * smoothstep(0.55, 1.0, orm.b) * 0.42;
}

float shine(float nh, float nl, float nv, float rough) {
	float a = rough * rough;
	float a2 = a * a;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float k = a * 0.5;
	return a2 / (PI * d * d) * 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float nv = max(dot(NORMAL, VIEW), 0.02);
	vec3 h = normalize(LIGHT + VIEW);
	float nh = max(dot(NORMAL, h), 0.0);
	// Red light travels furthest inside skin, so the edge of a shadow is warm.
	vec3 round_ = vec3(0.20, 0.11, 0.085);
	vec3 soft = clamp((vec3(nl) + round_) / ((1.0 + round_) * (1.0 + round_)), 0.0, 1.0);
	// Through ears and nostrils against the light.
	vec3 through = BACKLIGHT * pow(clamp(dot(-LIGHT, normalize(VIEW + NORMAL * 0.4)) * 0.5 + 0.5, 0.0, 1.0), 2.0) * (1.0 - max(nl, 0.0));
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (soft / PI + through);
	if (nl > 0.0) {
		// Rough as skin is, it never becomes a mirror at the edge.
		float f = 0.028 + 0.30 * pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0);
		float s = shine(nh, nl, nv, ROUGHNESS) * 0.72 + shine(nh, nl, nv, ROUGHNESS * 0.62) * 0.28;
		// Down: only seen at the very edge, where many hairs line up.
		float down = pow(max(1.0 - nv, 0.0), 4.0) * 0.045;
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * nl * (s * f + down) * SPECULAR_AMOUNT * mix(0.35, 1.0, open);
	}
}
