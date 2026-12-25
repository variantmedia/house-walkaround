shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Trunks and boughs, moving exactly as the leaves on them do.
#include "plant.gdshaderinc"
uniform sampler2D diff_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float normal_depth = 1.5;
varying float v_ao;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	sway(world, normal, world, max(INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.z * 1024.0, plant_id), COLOR, false);
	mat3 back = inverse(mat3(MODEL_MATRIX));
	VERTEX = back * (world - MODEL_MATRIX[3].xyz);
	NORMAL = normalize(back * normal);
	v_ao = clamp(COLOR.g * 1.6, 0.0, 1.0);
}

void fragment() {
	vec3 arm = texture(arm_tex, UV).rgb;
	ALBEDO = texture(diff_tex, UV).rgb * tint * v_ao;
	NORMAL_MAP = texture(nor_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	AO = arm.r;
	ROUGHNESS = arm.g;
	SPECULAR = 0.3;
}
