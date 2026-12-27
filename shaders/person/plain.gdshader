shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// Small parts coloured by vertex: teeth and tongue, lashes, the hair tie, and the scalp under the hair.
#include "res://shaders/person/person.gdshaderinc"
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness = 0.5;
uniform float gloom = 0.0;     // for the mouth: dark unless light reaches in

void fragment() {
	if (!IN_SHADOW_PASS && faded(FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = COLOR.rgb * tint * (1.0 - gloom);
	ROUGHNESS = roughness;
	SPECULAR = 0.35;
	AO = 1.0 - gloom;
	AO_LIGHT_AFFECT = gloom;
}

#include "res://shaders/person/mobile_light.gdshaderinc"
