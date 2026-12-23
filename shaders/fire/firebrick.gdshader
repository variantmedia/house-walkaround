shader_type spatial;
// Sooty brick, lit cell by cell by the simulated fire.
#include "res://shaders/fire/fire_common.gdshaderinc"
uniform sampler2D diff_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
varying vec3 world_normal;
varying vec3 own;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; own = VERTEX; world_normal = MODEL_NORMAL_MATRIX * NORMAL; }

void fragment() {
	vec3 wn = normalize(world_normal);
	float n = textureLod(noise_tex, own * 0.9, 0.0).r;
	// Soot is thickest above the fire; the hottest bricks burn clean
	float soot = smoothstep(0.25, 1.1, own.y * 0.8 + n * 0.9 - 0.25) * 0.75 + 0.15;
	ALBEDO = texture(diff_tex, UV * 0.8).rgb * COLOR.rgb * 1.6 * mix(vec3(0.85), vec3(0.10, 0.095, 0.09), soot);
	NORMAL_MAP = texture(nor_tex, UV * 0.8).rgb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	float light = textureLod(fire_tex, fire_at(world + wn * 0.05), 0.0).a * fire_live;
	EMISSION = ALBEDO * vec3(1.0, 0.36, 0.10) * min(light, 2.5) * 0.55;
}
