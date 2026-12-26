shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Skin: painted colour, pores up close, light that spreads under the surface and glows through ears and fingers.
#include "res://shaders/person/person.gdshaderinc"
uniform sampler2D skin_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic; // g rough, b thin
uniform float scatter = 0.35;
instance uniform float flush = 0.0;   // warmed by the fire or by running
instance uniform float chill = 0.0;
varying vec2 rest;

void vertex() {
	rest = UV2;
}

void fragment() {
	if (!IN_SHADOW_PASS && faded(FRAGCOORD.xy)) {
		discard;
	}
	vec3 c = texture(skin_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	float near = smoothstep(1.6, 0.35, -VERTEX.z);
	float pore = near > 0.0 ? mottle(UV * 1500.0) * 0.6 + mottle(UV * 3100.0) * 0.4 : 0.5;
	float cheek = exp(-pow((abs(rest.x) - 0.045) / 0.020, 2.0) - pow((rest.y - 1.560) / 0.020, 2.0)) + exp(-pow(rest.x / 0.012, 2.0) - pow((rest.y - 1.557) / 0.012, 2.0));
	cheek = min(cheek, 1.0) * step(1.4, rest.y);
	c = mix(c, c * vec3(1.06, 0.76, 0.72), cheek * flush * 0.75);
	c = mix(c, c * vec3(0.93, 0.97, 1.03), chill * 0.5);
	float wet = wetness(rest);
	ALBEDO = c * mix(1.0, 0.90, wet);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.85;
	ROUGHNESS = clamp(orm.g + (pore - 0.5) * 0.14 * near - wet * 0.26, 0.16, 1.0);
	SPECULAR = 0.42;
	SSS_STRENGTH = scatter;
	// Shadowed under the collar and in the cuffs.
	AO = mix(0.25, 1.0, smoothstep(1.375, 1.435, rest.y)) * COLOR.r + (1.0 - COLOR.r);
	AO_LIGHT_AFFECT = 0.5;
	BACKLIGHT = vec3(0.26, 0.075, 0.045) * smoothstep(0.55, 1.0, orm.b) * 0.42;
}
