shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// Boards still wet from splashes: darker and glossy by the drain, drying out in a ragged edge.
// UV.x = -1 to 1 across, UV.y = 0 far from the drain to 1 beside it.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

void fragment() {
	float n = texture(noise_tex, UV * vec2(0.9, 0.45)).r * 0.65 + texture(noise_tex, UV * vec2(3.1, 1.5) + 0.3).r * 0.35;
	float wet = UV.y * 1.15 - pow(abs(UV.x), 3.0) * 0.55 - 0.42 + (n - 0.5) * 1.15;
	float film = smoothstep(0.02, 0.22, wet);
	// A few drops thrown further out.
	float drops = smoothstep(0.80, 0.86, texture(noise_tex, UV * vec2(9.0, 4.4) + 0.7).r) * smoothstep(0.15, 0.75, UV.y) * (1.0 - abs(UV.x));
	ALBEDO = vec3(0.012, 0.007, 0.004);
	ROUGHNESS = 0.10;
	SPECULAR = 0.5;
	ALPHA = clamp(film * 0.66 + drops * 0.45, 0.0, 0.70);
}
