shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Hair for Balanced and High, after hair.gdshader: narrower locks with strands a dot or two wide, deep brown at the roots
// and warm chestnut toward the ends. Two shines slide along the strands, a pale one off their surface and a coloured one
// from inside them, broken up from strand to strand so that they never join into a band.
// Cut out rather than blended, and without alpha to coverage: with that Godot draws it among the transparent things, where
// neither the shade in corners nor the focus of the picture knows it is there. The single hairs over it soften its edge.
// COLOR: r how far from the root, g a shade of its own, b how loose it lies.
#include "res://shaders/person/person.gdshaderinc"
#include "res://shaders/person/fine_light.gdshaderinc"
uniform sampler2D strand_tex : filter_linear_mipmap_anisotropic, repeat_disable; // r shade, g height, a cover
uniform vec3 root_colour : source_color = vec3(0.125, 0.082, 0.060);
uniform vec3 tip_colour : source_color = vec3(0.335, 0.218, 0.150);
uniform vec3 shine_colour : source_color = vec3(0.86, 0.78, 0.70);
uniform float sheen = 1.0;
uniform float cut = 0.40;
varying vec3 strand;
varying vec2 rest;
varying float wetted;
varying float broken;
varying float deep;

void vertex() {
	rest = UV2;
	// Loose hair stirs by itself, a little.
	float t = game_time * 1.3 + COLOR.g * 40.0;
	VERTEX += vec3(sin(t), 0.0, cos(t * 0.8)) * 0.0010 * COLOR.b * COLOR.r;
}

void fragment() {
	if (!IN_SHADOW_PASS && faded(FRAGCOORD.xy)) {
		discard;
	}
	vec4 s = texture(strand_tex, UV);
	// Hold the cover steady as strands get smaller than a pixel.
	float lod = max(textureQueryLod(strand_tex, UV).x, 0.0);
	ALPHA = s.a;
	ALPHA_SCISSOR_THRESHOLD = cut / (1.0 + lod * 0.28);
	wetted = wetness(rest);
	float shade = clamp((s.r - 0.5) * 0.95 + mix(0.5, COLOR.g, 0.62), 0.0, 1.0);
	vec3 c = mix(root_colour, tip_colour, clamp(shade * 0.80 + (COLOR.r - 0.25) * 0.34, 0.0, 1.0));
	// Low between the strands, and low in the layers, little light arrives.
	deep = mix(0.34, 1.0, smoothstep(0.05, 0.75, s.g)) * mix(0.62, 1.0, smoothstep(0.0, 0.25, COLOR.b));
	ALBEDO = c * mix(0.55, 1.08, deep) * mix(1.0, 0.45, wetted);
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	broken = s.r - 0.5 + (COLOR.g - 0.5) * 0.15;
	// UV.y runs down the strand and UV.x across it.
	strand = normalize(BINORMAL + n * broken * 0.42);
	NORMAL = n;
	ROUGHNESS = mix(0.60, 0.30, wetted);
	AO = deep;
	AO_LIGHT_AFFECT = 0.45;
	SPECULAR = 0.22;
}

float lobe(vec3 t, vec3 h, float width) {
	float d = dot(t, h);
	return exp(-d * d / (width * width));
}

void light() {
	vec3 l = LIGHT;
	float nl = dot(NORMAL, l);
	vec3 lit = eased(LIGHT_COLOR) * ATTENUATION;
	// Light wraps round a head of hair rather than stopping at an edge.
	float wrap = clamp((nl + 0.38) / 1.38, 0.0, 1.0);
	float sin_tl = sqrt(max(1.0 - pow(dot(strand, l), 2.0), 0.0));
	DIFFUSE_LIGHT += lit * wrap * mix(1.0, sin_tl, 0.7) / PI;
	vec3 h = normalize(l + VIEW);
	float facing = clamp(nl * 1.8 + 0.45, 0.0, 1.0);
	float first = lobe(normalize(strand + NORMAL * 0.10), h, mix(0.105, 0.065, wetted));
	float second = lobe(normalize(strand - NORMAL * 0.14), h, 0.235);
	vec3 spec = shine_colour * first * mix(0.050, 0.20, wetted) + ALBEDO * second * 0.95;
	// Through thin hair against the light.
	float through = pow(clamp(dot(-VIEW, l), 0.0, 1.0), 5.0) * 0.6;
	SPECULAR_LIGHT += lit * (spec * facing * sheen * mix(0.35, 1.0, deep) + ALBEDO * through) * SPECULAR_AMOUNT;
}
