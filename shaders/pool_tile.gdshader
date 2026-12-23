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
// Light focused by the simulated surfaces of the pool and the hot tub
uniform sampler2D pool_caustic : filter_linear, repeat_disable, hint_default_white;
uniform vec4 pool_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float pool_live = 0.0;
uniform sampler2D tub_caustic : filter_linear, repeat_disable, hint_default_white;
uniform vec4 tub_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float tub_live = 0.0;
uniform float tub_y = 0.55;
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
	vec2 in_tub = (world.xz - tub_rect.xy) / tub_rect.zw;
	bool tub = tub_live > 0.5 && all(greaterThan(in_tub, vec2(0.0))) && all(lessThan(in_tub, vec2(1.0)));
	float level = tub ? tub_y : water_y;
	float under = smoothstep(level + 0.01, level - 0.10, world.y);
	// Tiles stay dark and glossy where waves have just wetted them.
	float wet = smoothstep(level + 0.07, level + 0.015, world.y);
	ALBEDO *= mix(1.0, 0.72, wet * (1.0 - under));
	ROUGHNESS = mix(ROUGHNESS, 0.08, wet);
	if (caustics_on > 0.5) {
		vec3 c;
		vec2 lean = (level - world.y) * vec2(0.22, -0.16);
		if (tub) {
			c = texture(tub_caustic, in_tub + lean / tub_rect.zw).rgb;
		} else if (pool_live > 0.5) {
			c = texture(pool_caustic, (world.xz + lean - pool_rect.xy) / pool_rect.zw).rgb;
		} else {
			vec2 q = world.xz + world.y * vec2(0.35, 0.22);
			float a = texture(caustic_tex, q * 0.42 + vec2(TIME * 0.018, TIME * 0.013)).r;
			float b = texture(caustic_tex, q * 0.37 - vec2(TIME * 0.015, TIME * -0.011) + 0.31).r;
			c = vec3(1.0 + pow(min(a, b), 1.5) * 1.6);
		}
		EMISSION = ALBEDO * vec3(0.85, 1.0, 0.88) * max(c - 0.75, 0.0) * caustic_strength * under * (0.35 + 0.65 * max(wn.y, 0.0));
	}
}
