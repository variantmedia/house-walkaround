shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// Lashes and brows, hair by hair. From further off a hair is thinner than a pixel, so it takes on the colour
// that hair and skin make together; otherwise it breaks up into dark specks.
#include "res://shaders/person/person.gdshaderinc"
uniform float roughness = 0.85;
uniform float width = 0.00020; // of a hair, in metres

void fragment() {
	if (!IN_SHADOW_PASS && faded(FRAGCOORD.xy)) {
		discard;
	}
	float pixel = 2.0 * abs(VERTEX.z) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float part = clamp(width / pixel, 0.0, 1.0);
	// Brows are lighter than lashes, and more skin shows between them.
	vec3 between = mix(vec3(0.105, 0.060, 0.042), vec3(0.255, 0.150, 0.100), smoothstep(0.02, 0.05, COLOR.r));
	ALBEDO = mix(between, COLOR.rgb, smoothstep(0.15, 0.95, part));
	ROUGHNESS = roughness;
	SPECULAR = mix(0.12, 0.35, part);
	SSS_STRENGTH = 0.15 * (1.0 - part);
}

#include "res://shaders/person/mobile_light.gdshaderinc"
