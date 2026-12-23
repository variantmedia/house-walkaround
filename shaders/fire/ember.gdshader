shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, shadows_disabled, fog_disabled, depth_draw_never;
// One spark or flake: hot colour from the particle, soft round edge.
uniform float energy = 6.0;
uniform float ash = 0.0;
uniform vec3 ash_color : source_color = vec3(0.30, 0.27, 0.25);

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float round_edge = 1.0 - smoothstep(0.45, 1.0, dot(q, q));
	float flake = round_edge * ash * COLOR.a * 0.55;
	ALBEDO = (COLOR.rgb * energy * COLOR.a + ash_color * 0.10 * ash) * round_edge;
	ALPHA = flake;
}
