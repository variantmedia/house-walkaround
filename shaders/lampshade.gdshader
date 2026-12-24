shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Linen lampshade with the bulb glowing through it: brightest beside the bulb, amber towards the rims,
// with the slubs of the weave showing. The lamp's own light would burn it out, so a lit shade ignores it.
uniform sampler2D weave_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 cloth : source_color = vec3(0.86, 0.76, 0.60);
uniform float bulb_height = 0.435;
uniform float energy = 1.2;
instance uniform float lit = 1.0;
varying float height;

void vertex() { height = VERTEX.y; }

void fragment() {
	float weave = dot(texture(weave_tex, UV * vec2(5.0, 9.0)).rgb, vec3(0.45, 0.4, 0.15)) * 2.1;
	float slub = dot(texture(weave_tex, UV * vec2(0.9, 3.7) + 0.37).rgb, vec3(0.333)) * 2.0;
	float thread = clamp(0.35 + 0.42 * weave + 0.26 * slub, 0.3, 1.5);
	float near = exp(-pow((height - bulb_height) / 0.075, 2.0));
	// A stitched band at each rim lets less light through.
	float band = 1.0 - 0.45 * (smoothstep(0.345, 0.341, height) + smoothstep(0.535, 0.539, height));
	float face = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	vec3 glow = mix(vec3(1.0, 0.40, 0.12), vec3(1.0, 0.57, 0.24), near * (0.45 + 0.55 * face));
	ALBEDO = cloth * thread * mix(1.0, 0.02, lit);
	EMISSION = glow * thread * band * (0.62 + 0.80 * near * (0.35 + 0.65 * face)) * energy * lit;
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
}
