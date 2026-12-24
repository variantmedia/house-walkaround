shader_type spatial;
render_mode blend_premul_alpha, cull_back, depth_draw_never, shadows_disabled, specular_schlick_ggx;
// Bottles, tumblers and stemware. Glass shows as what it reflects, darkest at its edges, so it
// never turns milky under the lamps. Vertex colour (x1.6) is the colour of the glass itself.
uniform float body : hint_range(0.0, 1.0) = 0.05;       // how much clear glass dims what is behind it
uniform float edge_dark : hint_range(0.0, 1.0) = 0.30;
uniform float tinted : hint_range(0.0, 1.0) = 0.0;      // 1: use the vertex colour

void fragment() {
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 3.0);
	vec3 own = mix(vec3(0.90), clamp(COLOR.rgb * 1.6, 0.0, 1.0), tinted);
	float stain = 1.0 - min(own.r, min(own.g, own.b));
	stain = smoothstep(0.15, 0.85, stain);
	float cover = clamp(body + stain * 0.62 + rim * edge_dark, 0.0, 0.92);
	// Light coming through coloured glass keeps its colour
	ALBEDO = own * own * (0.10 + 0.55 * stain) * cover;
	// A pale line where the wall is seen edge-on keeps clear glass readable against anything
	float line = pow(1.0 - ndv, 3.5) * (1.0 - stain);
	EMISSION = own * own * stain * 0.012 + vec3(0.21, 0.185, 0.15) * line;
	ALPHA = cover;
	METALLIC = 0.0;
	ROUGHNESS = 0.05;
	SPECULAR = 0.5 + 0.5 * rim;
}
