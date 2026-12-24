shader_type spatial;
// Wine, spirits and beer inside a glass. Opaque, but it glows a little where light would
// come through the thin edges, which reads as liquid and costs no sorting or refraction.
uniform float depth_glow : hint_range(0.0, 2.0) = 0.55;

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	vec3 tint = COLOR.rgb * 1.6;
	ALBEDO = tint * mix(0.45, 1.1, edge);
	ROUGHNESS = 0.05;
	SPECULAR = 0.55;
	BACKLIGHT = tint * 0.6;
	EMISSION = tint * tint * edge * depth_glow * 0.10;
}
