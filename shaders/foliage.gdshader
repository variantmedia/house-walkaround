shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
// Leaf cards. Vertex colour (scaled by 1/1.6 on export): r = sway, g = ambient
// occlusion, b = random. Per-instance custom data x = tint, y = brightness.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float brightness = 1.0;
uniform float normal_depth = 0.7;
uniform float cutoff = 0.42;
uniform float translucency = 0.35;
uniform float sway_amount = 0.05;
uniform float sway_speed = 1.0;
global uniform float wind_strength;
varying vec3 v_tint;
varying float v_ao;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = dot(origin.xz, vec2(0.21, 0.17));
	float gust = 0.55 + 0.45 * sin(TIME * 0.33 + phase * 0.6);
	float s = sin(TIME * 1.1 * sway_speed + phase + world.y * 0.35) + 0.45 * sin(TIME * 2.7 * sway_speed + dot(world, vec3(1.7, 0.9, 1.3)));
	float amount = COLOR.r * 1.6 * sway_amount * wind_strength * gust * s;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * vec3(amount, -abs(amount) * 0.25, amount * 0.6));
	v_ao = clamp(COLOR.g * 1.6, 0.0, 1.0);
	float r = fract(COLOR.b * 1.6 + INSTANCE_CUSTOM.x);
	v_tint = mix(tint, tint_b, r) * brightness * mix(0.85, 1.15, fract(r * 7.31));
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	// Keep coverage as mip levels blur the alpha channel.
	vec2 px = UV * vec2(textureSize(albedo_tex, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = clamp(t.a * (1.0 + lod * 0.22), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	ALBEDO = t.rgb * v_tint * mix(0.45, 1.0, v_ao);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	AO = v_ao;
	AO_LIGHT_AFFECT = 0.5;
	ROUGHNESS = 0.72;
	SPECULAR = 0.25;
	BACKLIGHT = ALBEDO * translucency;
}
