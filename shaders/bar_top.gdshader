shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Bar top: walnut under many coats of varnish. Elbows have thinned it along the customers' edge,
// years of glasses have left faint rings, and fine scratches show only in the shine.
uniform sampler2D diff_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.62, 0.46, 0.36);
varying vec3 place;
varying float level;

vec2 hash2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }

// Rings left by wet glasses, a few to the metre.
float rings(vec2 p) {
	float r = 0.0;
	vec2 cell = floor(p * 4.5);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			vec2 h = hash2(c);
			if (h.x > 0.42) continue;
			vec2 q = p - (c + 0.2 + 0.6 * h.yx) / 4.5;
			float size = 0.030 + 0.012 * h.y;
			float d = abs(length(q) - size);
			float broken = smoothstep(0.25, 0.65, texture(noise_tex, vec2(atan(q.y, q.x) * 0.16, h.x * 9.0)).r + 0.12);
			r = max(r, smoothstep(0.0032, 0.0008, d) * broken);
		}
	}
	return r;
}

void vertex() {
	place = VERTEX;
	level = NORMAL.y;
}

void fragment() {
	// Three broad planks, each with its own figure.
	float plank = floor((place.z + 0.27) / 0.225);
	vec2 uv = vec2(UV.x + plank * 0.37, UV.y * 0.62 + plank * 0.53);
	float joint = abs(fract((place.z + 0.27) / 0.225) - 0.5) * 0.225;
	float seam = smoothstep(0.1115, 0.1123, joint) * step(0.5, level);
	vec3 arm = texture(arm_tex, uv).rgb;
	float broad = texture(noise_tex, place.xz * vec2(0.55, 0.9)).r;
	float fine = texture(noise_tex, place.xz * vec2(3.0, 11.0)).r;
	float elbows = smoothstep(0.22, 0.37, place.z) * smoothstep(0.30, 0.62, broad * 0.7 + fine * 0.3 + 0.12);
	float top = smoothstep(0.6, 0.95, level);
	float ring = rings(place.xz) * top;
	vec3 wood = texture(diff_tex, uv).rgb * tint * (0.88 + 0.16 * hash2(vec2(plank, 3.0)).x);
	wood = mix(wood, wood * 1.28 + 0.010, elbows * 0.65);
	wood *= 1.0 - 0.22 * ring - 0.55 * seam;
	ALBEDO = wood;
	float scratch = texture(noise_tex, place.xz * vec2(0.8, 23.0) + 0.3).r;
	ROUGHNESS = clamp(0.16 + (broad - 0.5) * 0.16 + elbows * 0.16 + ring * 0.22 + smoothstep(0.62, 0.8, scratch) * 0.10 * top, 0.09, 0.7);
	vec3 bend = fwidth(NORMAL);
	ROUGHNESS = min(sqrt(ROUGHNESS * ROUGHNESS + min(dot(bend, bend), 0.7)), 0.97);
	SPECULAR = 0.55;
	AO = arm.r;
	AO_LIGHT_AFFECT = 0.3;
	NORMAL_MAP = texture(nor_tex, uv).rgb;
	NORMAL_MAP_DEPTH = 0.22;
}
