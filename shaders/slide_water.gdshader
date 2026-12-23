shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Thin sheet of water racing down the flume. UV.y is metres along the slide.
uniform sampler2D noise_tex : filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
void fragment() {
	vec2 q = vec2(UV.x * 0.8, UV.y * 0.42 - TIME * 1.35);
	float a = texture(noise_tex, q).r;
	float b = texture(noise_tex, q * vec2(2.7, 1.9) + vec2(0.2, -TIME * 0.7)).r;
	float streak = smoothstep(0.36, 0.66, a * 0.62 + b * 0.42);
	float edge = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	ALBEDO = mix(vec3(0.55, 0.78, 0.80), vec3(0.95), streak);
	ALPHA = edge * (0.30 + 0.62 * streak);
	NORMAL_MAP = texture(normal_tex, q * vec2(1.0, 1.3)).rgb;
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = 0.07;
	SPECULAR = 0.6;
}
