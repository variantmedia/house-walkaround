shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// Cable-knit wool. UV is in metres along the knitting. COLOR.r: 1 on the ribbed collar, cuffs and hem.
#include "res://shaders/person/person.gdshaderinc"
#include "res://shaders/person/touch.gdshaderinc"
uniform sampler2D knit_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D knit_orm : filter_linear_mipmap_anisotropic, repeat_enable; // r shade in the hollows, b height
uniform sampler2D rib_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rib_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 yarn : source_color = vec3(0.735, 0.655, 0.545);
uniform float tile = 0.12;
varying vec2 rest;
varying float band;
// How far the hem and the slack of each sleeve hang from where her body carries them: scripts/person/person_cloth.gd.
instance uniform vec3 hem = vec3(0.0);
instance uniform vec3 sleeve_left = vec3(0.0);
instance uniform vec3 sleeve_right = vec3(0.0);
instance uniform float ripple = 0.0;

void vertex() {
	rest = UV2;
	band = COLOR.r;
	float across = abs(UV2.x);
	float low = smoothstep(1.06, 0.86, UV2.y) * smoothstep(0.30, 0.24, across);
	float slack = smoothstep(0.27, 0.36, across) * smoothstep(0.475, 0.435, across);
	vec3 pull = hem * low * low + (UV2.x > 0.0 ? sleeve_left : sleeve_right) * slack;
	vec3 n = normalize(NORMAL);
	float out_ = dot(pull, n);
	// Pulled away from her it fills; pressed to her it can only lie flat. Along her it drags a little.
	VERTEX += n * max(out_, 0.0) + (pull - n * out_) * 0.45;
	float run = game_time * 11.0 + UV2.y * 46.0 + UV2.x * 17.0;
	VERTEX += n * ripple * (low * low + slack * 0.6) * 0.0045 * (1.0 + sin(run) * (0.6 + 0.4 * sin(run * 0.37 + 1.0)));
	VERTEX = give_way(VERTEX, MODEL_MATRIX);
}

void fragment() {
	if (!IN_SHADOW_PASS && faded(FRAGCOORD.xy)) {
		discard;
	}
	vec2 at = UV / tile;
	bool rib = band > 0.5;
	vec3 orm = rib ? texture(rib_orm, at).rgb : texture(knit_orm, at).rgb;
	float wet = wetness(rest);
	// Undyed wool is never one colour: darker flecks, and the odd paler hair.
	float fleck = mottle(UV * vec2(900.0, 420.0));
	vec3 c = yarn * mix(0.90, 1.08, mottle(UV * 60.0)) * mix(1.0, 0.72, smoothstep(0.80, 0.97, fleck)) * mix(1.0, 1.12, smoothstep(0.20, 0.05, fleck));
	c *= mix(vec3(0.62, 0.55, 0.48), vec3(1.05), orm.b * 0.7 + 0.3);
	// Fuzz catches light at the edge of the figure.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = mix(c * (1.0 + 0.55 * rim), c * vec3(0.40, 0.37, 0.34), wet);
	NORMAL_MAP = rib ? texture(rib_nor, at).rgb : texture(knit_nor, at).rgb;
	NORMAL_MAP_DEPTH = mix(1.15, 0.8, wet);
	ROUGHNESS = mix(0.95, 0.48, wet);
	SPECULAR = mix(0.12, 0.40, wet);
	AO = orm.r;
	if (!FRONT_FACING) {
		// The inside of a cuff or the hem, seen past her wrist: plain knitting in the shade.
		ALBEDO *= 0.42;
		AO = 0.35;
	}
	AO_LIGHT_AFFECT = 0.45;
	BACKLIGHT = c * 0.05 * (1.0 - wet);
}

#include "res://shaders/person/mobile_light.gdshaderinc"
