shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
// Grass blades, petals, and pots that swing with what grows in them: solid
// geometry, so no alpha test. Per-instance custom data as in leaf.gdshader.
#include "plant.gdshaderinc"
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float brightness = 1.0;
uniform float translucency = 0.0;
uniform bool petal = false; // vertex colour is a colour, shaded by the instance, except where UV.x is 2: that is stem
uniform bool whole = false; // one flower, which moves without bending
uniform bool rigid = false; // vertex colour is a colour, and the shape never bends
uniform float rough = 0.9;
varying vec3 v_tint;
varying float v_ao;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec4 c = petal || rigid ? vec4(0.3, 0.6, fract(INSTANCE_CUSTOM.x * 5.0) * 0.6, 0.0) : COLOR;
	sway(world, normal, whole ? MODEL_MATRIX[3].xyz : world, max(INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.z * 1024.0, plant_id), c, rigid);
	mat3 back = inverse(mat3(MODEL_MATRIX));
	VERTEX = back * (world - MODEL_MATRIX[3].xyz);
	NORMAL = normalize(back * normal);
	v_ao = petal || rigid ? 1.0 : clamp(COLOR.g * 1.6, 0.0, 1.2);
	float r = fract(COLOR.b * 1.6 + INSTANCE_CUSTOM.x);
	v_tint = rigid ? COLOR.rgb * 1.6 : (petal ? COLOR.rgb * 1.6 * (UV.x > 1.5 ? vec3(0.19, 0.35, 0.13) : mix(tint, tint_b, INSTANCE_CUSTOM.x)) : mix(tint, tint_b, r)) * brightness * mix(0.85, 1.15, fract(r * 7.31));
}

void fragment() {
	ALBEDO = v_tint * mix(0.4, 1.0, min(v_ao, 1.0));
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = petal ? 0.62 : rough;
	SPECULAR = petal ? 0.3 : (rigid ? 0.4 : 0.12);
	BACKLIGHT = ALBEDO * translucency;
}
