shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx, alpha_to_coverage;
// Leaves cut from a texture. See plant.gdshaderinc for the vertex colours.
// Per-instance custom data: x = tint, y and z = which plant it belongs to.
#include "plant.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float brightness = 1.0;
uniform float normal_depth = 0.7;
uniform float cutoff = 0.42;
uniform float translucency = 0.35;
uniform float gloss = 0.15;
uniform float underside = 0.35; // how much paler the back of a leaf is
varying vec3 v_tint;
varying float v_ao;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 stem = CUSTOM0.w > 0.5 ? mix((MODEL_MATRIX * vec4(CUSTOM0.xyz, 1.0)).xyz, world, 0.25) : world;
	sway(world, normal, stem, max(INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.z * 1024.0, plant_id), COLOR, false);
	mat3 back = inverse(mat3(MODEL_MATRIX));
	VERTEX = back * (world - MODEL_MATRIX[3].xyz);
	NORMAL = normalize(back * normal);
	v_ao = rigged ? clamp(COLOR.g * 1.6, 0.0, 1.0) : 1.0;
	float r = fract((rigged ? floor(COLOR.a * 15.94) * 0.382 + COLOR.b * 1.6 : 0.0) + INSTANCE_CUSTOM.x);
	v_tint = mix(tint, tint_b, r) * brightness * mix(0.85, 1.15, fract(r * 7.31));
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	// Keep coverage as mip levels blur the alpha channel.
	vec2 px = UV * vec2(textureSize(albedo_tex, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = clamp(t.a * (1.0 + lod * 0.22), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	// With MSAA on, soft edges instead of stair steps.
	ALPHA_ANTIALIASING_EDGE = cutoff + 0.18;
	ALPHA_TEXTURE_COORDINATE = px;
	vec3 c = t.rgb * v_tint * mix(0.45, 1.0, v_ao);
	float back = FRONT_FACING ? 0.0 : underside;
	ALBEDO = mix(c, mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))), 0.35) * 1.5, back);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth * (1.0 - back);
	AO = v_ao;
	AO_LIGHT_AFFECT = 0.5;
	ROUGHNESS = mix(0.88, 0.30, gloss * (1.0 - back));
	SPECULAR = mix(0.14, 0.42, gloss);
	BACKLIGHT = ALBEDO * translucency;
}
