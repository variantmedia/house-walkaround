shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_lambert_wrap;
// Falling sheet from the hot tub. UV.x across, UV.y down.
uniform sampler2D noise_tex : filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.80, 0.93, 0.95);
uniform float speed = 1.4;
void fragment() {
	float fall = TIME * speed;
	float a = texture(noise_tex, vec2(UV.x * 1.6, UV.y * 0.35 - fall * 0.42)).r;
	float b = texture(noise_tex, vec2(UV.x * 4.1 + 0.3, UV.y * 0.6 - fall * 0.71)).r;
	float strands = smoothstep(0.28, 0.75, a * 0.6 + b * 0.5);
	float edge = smoothstep(0.0, 0.09, UV.x) * smoothstep(1.0, 0.91, UV.x);
	float torn = smoothstep(0.15, 0.55, edge + a * 0.5 - UV.y * 0.25);
	ALBEDO = tint;
	ALPHA = clamp((0.26 + strands * 0.72) * torn * mix(0.55, 1.0, UV.y), 0.0, 0.95);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((a - 0.5) * 1.4, 0.0, (b - 0.5) * 1.4, 0.0)).xyz);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	BACKLIGHT = vec3(0.45, 0.6, 0.6);
	EMISSION = tint * strands * 0.045;
}
