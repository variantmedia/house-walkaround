shader_type spatial;
render_mode specular_schlick_ggx;
// Wine, spirits and beer inside a glass. Opaque, so it costs no sorting or refraction. Colour deepens
// where you look through more of it and glows at the thin edges, as lit liquid does.
uniform float depth_glow : hint_range(0.0, 2.0) = 0.55;

void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = pow(1.0 - ndv, 1.6);
	vec3 tint = clamp(COLOR.rgb * 1.6, 0.0, 1.0);
	// Thick in the middle: strong colours grow richer, clear ones stay clear
	vec3 thick = pow(max(tint, vec3(0.004)), vec3(1.9));
	ALBEDO = mix(thick * 0.42, tint * 0.50, edge);
	ROUGHNESS = 0.04;
	SPECULAR = 0.35;
	BACKLIGHT = thick * 0.25;
	EMISSION = thick * (0.25 + edge) * depth_glow * 0.10;
}
