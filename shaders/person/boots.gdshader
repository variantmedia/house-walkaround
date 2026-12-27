shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Chestnut leather, waxed, scuffed at the toe. COLOR: b=1, g=0, r=wear on the uppers; other codes mark sole, heel, laces and eyelets.
#include "res://shaders/person/person.gdshaderinc"
uniform sampler2D leather_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leather_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 hide : source_color = vec3(0.300, 0.148, 0.075);
uniform vec3 scuffed : source_color = vec3(0.430, 0.255, 0.140);
uniform vec3 sole : source_color = vec3(0.090, 0.062, 0.045);
uniform vec3 welt : source_color = vec3(0.420, 0.290, 0.170);
uniform float tile = 0.07;
varying vec2 rest;
varying vec4 code;

void vertex() {
	rest = UV2;
	code = COLOR;
}

void fragment() {
	if (!IN_SHADOW_PASS && faded(FRAGCOORD.xy)) {
		discard;
	}
	vec2 at = UV / tile;
	vec3 orm = texture(leather_orm, at).rgb;
	float wet = wetness(rest);
	float wear = code.r;
	vec3 c = mix(hide, scuffed, clamp(wear * 0.45 + (orm.b - 0.5) * 0.9, 0.0, 1.0)) * orm.r;
	float rough = orm.g;
	float depth = 0.8;
	float metal = 0.0;
	if (code.g > 0.4) {                       // sole
		c = code.g < 0.7 ? welt * mix(0.8, 1.1, mottle(UV * 900.0)) : sole * mix(0.75, 1.2, mottle(UV * 300.0));
		rough = 0.8;
		depth = 0.25;
	} else if (code.b < 0.5) {
		if (code.r > 0.5) {                   // eyelets
			c = vec3(0.62, 0.45, 0.22);
			rough = 0.32;
			metal = 1.0;
			depth = 0.0;
		} else {                              // waxed laces
			c = vec3(0.30, 0.215, 0.135) * mix(0.75, 1.1, mottle(UV * vec2(500.0, 1500.0)));
			rough = 0.75;
			depth = 0.0;
		}
	}
	ALBEDO = mix(c, c * 0.55, wet);
	NORMAL_MAP = texture(leather_nor, at).rgb;
	NORMAL_MAP_DEPTH = depth;
	ROUGHNESS = mix(rough, 0.25, wet);
	METALLIC = metal;
	SPECULAR = 0.45;
}

#include "res://shaders/person/mobile_light.gdshaderinc"
