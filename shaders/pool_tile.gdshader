shader_type spatial;
// Glass mosaic with animated caustics below the waterline.
uniform sampler2D diff_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nor_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D arm_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D caustic_tex : filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform float caustic_strength = 0.6;
uniform float water_y = -0.12;
global uniform float caustics_on;
varying vec3 world;
varying vec3 wn;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}

void fragment() {
	ALBEDO = texture(diff_tex, UV).rgb * tint;
	NORMAL_MAP = texture(nor_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.6;
	vec3 arm = texture(arm_tex, UV).rgb;
	ROUGHNESS = arm.g;
	SPECULAR = 0.5;
	if (caustics_on > 0.5) {
		vec2 q = world.xz + world.y * vec2(0.35, 0.22);
		float a = texture(caustic_tex, q * 0.42 + vec2(TIME * 0.018, TIME * 0.013)).r;
		float b = texture(caustic_tex, q * 0.37 - vec2(TIME * 0.015, TIME * -0.011) + 0.31).r;
		float c = pow(min(a, b), 1.5) * 1.6;
		float under = smoothstep(water_y + 0.02, water_y - 0.12, world.y);
		EMISSION = ALBEDO * vec3(0.85, 1.0, 0.85) * c * caustic_strength * under * (0.45 + 0.55 * max(wn.y, 0.0));
	}
}
