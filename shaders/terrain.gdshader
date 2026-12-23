shader_type spatial;
// Blends lawn, forest floor, planting soil, flagstone path and rock from a baked mask.
// mask: r = path, g = forest floor, b = soil bed, a = lawn wear.
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;
uniform vec4 mask_rect; // x0, z0, 1/width, 1/depth
uniform sampler2D grass_d : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D forest_d : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D forest_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_d : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D path_d : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D path_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D path_arm : filter_linear_mipmap_anisotropic;
uniform sampler2D rock_d : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : filter_linear_mipmap;
uniform vec3 grass_tint : source_color = vec3(1.0);
uniform vec3 path_tint : source_color = vec3(1.0);
varying vec3 world;
varying vec3 world_n;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = NORMAL;
}

void fragment() {
	vec2 p = world.xz;
	vec4 m = texture(mask_tex, (p - mask_rect.xy) * mask_rect.zw);
	float n = texture(noise_tex, p * 0.11).r;
	float n2 = texture(noise_tex, p * 0.9).r;
	vec3 gd = texture(grass_d, p * 0.42).rgb * mix(0.75, 1.25, n) * grass_tint;
	gd = mix(gd, gd.grb * vec3(1.25, 0.9, 0.8), m.a * 0.35);
	vec3 gn = texture(grass_n, p * 0.42).rgb;
	vec3 fd = texture(forest_d, p * 0.37).rgb * mix(0.6, 1.0, n2);
	fd = mix(vec3(dot(fd, vec3(0.33))), fd, 0.55) * vec3(0.82, 0.80, 0.70);
	vec3 fn = texture(forest_n, p * 0.37).rgb;
	vec3 sd = texture(soil_d, p * 0.5).rgb * 0.62;
	vec3 sn = texture(soil_n, p * 0.5).rgb;
	vec2 puv = p * 0.5;
	vec3 pd = texture(path_d, puv).rgb * path_tint;
	vec3 pn = texture(path_n, puv).rgb;
	vec3 pa = texture(path_arm, puv).rgb;
	float f = smoothstep(0.35, 0.65, m.g + (n2 - 0.5) * 0.5);
	float s = smoothstep(0.35, 0.65, m.b + (n2 - 0.5) * 0.4);
	// Stones survive further out than the joints between them, so the edge is ragged.
	float stone = clamp(dot(pd, vec3(0.9)) * pa.r, 0.0, 1.0);
	float e = smoothstep(0.42, 0.58, m.r + (stone - 0.35) * 0.45 + (n2 - 0.5) * 0.18);
	vec3 col = mix(mix(gd, fd, f), sd, s);
	vec3 nm = mix(mix(gn, fn, f), sn, s);
	float rough = 0.95;
	float steep = smoothstep(0.80, 0.62, world_n.y);
	col = mix(col, texture(rock_d, world.xy * 0.2 + p.y * 0.1).rgb * 0.7, steep);
	col = mix(col, pd, e);
	nm = mix(nm, pn, e);
	rough = mix(rough, pa.g, e);
	ALBEDO = col;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = mix(1.0, 1.35, e);
	ROUGHNESS = rough;
	AO = mix(1.0, pa.r, e);
	SPECULAR = 0.35;
}
