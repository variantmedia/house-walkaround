shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
// The trunk of a fir near by, on Balanced and High: bark.gdshader, with its shade counted once and the change to a painted
// tree of fir_fine.gdshader.
#include "plant.gdshaderinc"
#include "moonlit.gdshaderinc"
uniform sampler2D diff_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float normal_depth = 1.5;
uniform vec2 swap = vec2(44.0, 52.0);
varying float v_ao;
varying flat float v_gone;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	sway(world, normal, world, max(INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.z * 1024.0, plant_id), COLOR, false);
	mat3 back = inverse(mat3(MODEL_MATRIX));
	VERTEX = back * (world - MODEL_MATRIX[3].xyz);
	NORMAL = normalize(back * normal);
	v_ao = clamp(COLOR.g * 1.6, 0.0, 1.0);
	v_gone = IN_SHADOW_PASS ? 0.0 : gone(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz, swap);
	if (v_gone >= 1.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (v_gone > 0.0 && sieve(FRAGCOORD.xy) < v_gone) {
		discard;
	}
	vec3 arm = texture(arm_tex, UV).rgb;
	ALBEDO = texture(diff_tex, UV).rgb * tint;
	NORMAL_MAP = texture(nor_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	AO = arm.r * v_ao;
	ROUGHNESS = arm.g;
	SPECULAR = 0.3;
	EMISSION = ALBEDO * sky_light * sky_amount * v_ao;
}
