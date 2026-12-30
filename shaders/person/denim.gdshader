shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Indigo twill. UV in metres. COLOR.r: worn pale on the thighs, knees and seat. COLOR.g: seams and turn-ups, where the paler inside shows.
#include "res://shaders/person/person.gdshaderinc"
#include "res://shaders/person/touch.gdshaderinc"
uniform sampler2D weave_tex : filter_linear_mipmap_anisotropic, repeat_enable; // r blue yarn, g height, b shade
uniform sampler2D weave_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 indigo : source_color = vec3(0.115, 0.160, 0.250);
uniform vec3 worn : source_color = vec3(0.330, 0.410, 0.510);
uniform vec3 undyed : source_color = vec3(0.640, 0.640, 0.610);
uniform float tile = 0.08;
varying vec2 rest;

void vertex() {
	rest = UV2;
	VERTEX = give_way(VERTEX, MODEL_MATRIX);
}

void fragment() {
	if (!IN_SHADOW_PASS && faded(FRAGCOORD.xy)) {
		discard;
	}
	vec2 at = UV / tile;
	vec3 w = texture(weave_tex, at).rgb;
	float wet = wetness(rest);
	float patches = mottle(UV * 26.0) * 0.6 + mottle(UV * 75.0) * 0.4;
	float wear = clamp(COLOR.r * 0.62 + (patches - 0.5) * 0.14 + w.g * 0.12 - 0.05, 0.0, 1.0);
	vec3 blue = mix(indigo, worn, wear);
	vec3 c = mix(undyed * mix(0.55, 1.0, wear), blue, clamp(w.r * 1.15, 0.0, 1.0));
	float cuff = COLOR.g * smoothstep(0.30, 0.10, rest.y);
	c = mix(c, mix(undyed, worn, 0.45) * mix(0.75, 1.05, w.g), cuff * 0.85);
	c *= mix(1.0, 0.72, COLOR.g * (1.0 - cuff));
	ALBEDO = mix(c, c * vec3(0.36, 0.38, 0.44), wet);
	NORMAL_MAP = texture(weave_nor, at).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = mix(0.88, 0.42, wet);
	SPECULAR = mix(0.20, 0.42, wet);
	AO = w.b;
}

#include "res://shaders/person/mobile_light.gdshaderinc"
