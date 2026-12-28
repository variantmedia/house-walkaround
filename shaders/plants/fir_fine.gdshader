shader_type spatial;
render_mode cull_disabled;
// The needles of a fir near by, on Balanced and High. Moves as leaf.gdshader does; the light on it is moonlit.gdshaderinc.
// Per-instance custom data: x = tint, y and z = which plant it belongs to.
#include "plant.gdshaderinc"
#include "moonlit.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float brightness = 2.2;
uniform float normal_depth = 0.7;
uniform float cutoff = 0.40;
uniform vec2 swap = vec2(44.0, 52.0); // metres over which the painted tree takes over: see woods.gd
varying vec3 v_tint;
varying float v_ao;
varying float v_thin;
varying flat float v_gone;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	sway(world, normal, world, max(INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.z * 1024.0, plant_id), COLOR, false);
	mat3 back = inverse(mat3(MODEL_MATRIX));
	VERTEX = back * (world - MODEL_MATRIX[3].xyz);
	NORMAL = normalize(back * normal);
	v_ao = clamp(COLOR.g * 1.6, 0.0, 1.0);
	v_thin = clamp(COLOR.r * 1.6, 0.0, 1.0) * v_ao;
	float r = fract(floor(COLOR.a * 15.94) * 0.382 + COLOR.b * 1.6 + INSTANCE_CUSTOM.x);
	v_tint = mix(tint, tint_b, r) * brightness * mix(0.85, 1.15, fract(r * 7.31));
	v_gone = IN_SHADOW_PASS ? 0.0 : gone(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz, swap);
	if (v_gone >= 1.0) {
		VERTEX = vec3(0.0); // nothing left to draw
	}
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	vec2 px = UV * vec2(textureSize(albedo_tex, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	float cover = clamp(t.a * (1.0 + lod * 0.22), 0.0, 1.0);
	if (v_gone > 0.0 && sieve(FRAGCOORD.xy) < v_gone) {
		cover = 0.0;
	}
	ALPHA = cover;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	// Shade counts once, as less light from the sky and a little less of everything.
	ALBEDO = by_moon(t.rgb * v_tint) * mix(0.75, 1.0, v_ao);
	// Light the tree as a round thing, whichever face of a card this is.
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	AO = v_ao;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	EMISSION = ALBEDO * sky_light * sky_amount * v_ao;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	vec3 power = LIGHT_COLOR * ATTENUATION / PI;
	float against = pow(clamp(dot(-LIGHT, VIEW) * 0.5 + 0.5, 0.0, 1.0), 4.0);
	DIFFUSE_LIGHT += power * (clamp((facing + 0.45) / 2.1025, 0.0, 1.0) + through * v_thin * (0.35 + against) * clamp(0.6 - facing, 0.0, 1.0));
	if (LIGHT_IS_DIRECTIONAL) {
		float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		SPECULAR_LIGHT += power * silver * against * v_thin * (0.35 + edge);
	}
}
