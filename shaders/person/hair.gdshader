shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Hair: strands from a painted strip, two highlights that slide along them, and light through the thin ends.
// COLOR: r how far from the root, g a shade of its own, b how loose it lies.
#include "res://shaders/person/person.gdshaderinc"
uniform sampler2D strand_tex : filter_linear_mipmap_anisotropic, repeat_disable; // r shade, g height, a cover
uniform vec3 root_colour : source_color = vec3(0.070, 0.047, 0.036);
uniform vec3 tip_colour : source_color = vec3(0.205, 0.132, 0.086);
uniform vec3 shine : source_color = vec3(0.72, 0.62, 0.53);
uniform float cut = 0.42;
varying vec3 strand;
varying vec2 rest;
varying float wetted;

void vertex() {
	rest = UV2;
	// Loose hair stirs by itself, a little.
	float t = game_time * 1.3 + COLOR.g * 40.0;
	VERTEX += vec3(sin(t), 0.0, cos(t * 0.8)) * 0.0011 * COLOR.b * COLOR.r;
}

void fragment() {
	if (!IN_SHADOW_PASS && faded(FRAGCOORD.xy)) {
		discard;
	}
	vec4 s = texture(strand_tex, UV);
	ALPHA = s.a;
	// Hold the cover steady as strands get smaller than a pixel.
	float lod = textureQueryLod(strand_tex, UV).x;
	// Strands on their own thin out with distance instead, or they turn into wires.
	float stray = smoothstep(0.91, 1.0, COLOR.b);
	float far = smoothstep(0.7, 2.2, -VERTEX.z);
	ALPHA_SCISSOR_THRESHOLD = mix(cut / (1.0 + max(lod, 0.0) * 0.30), cut + far * 0.75, stray);
	wetted = wetness(rest);
	float shade = clamp(s.r * 0.85 + (COLOR.g - 0.5) * 0.85, 0.0, 1.0);
	vec3 c = mix(root_colour, tip_colour, clamp(shade * 0.75 + COLOR.r * 0.30, 0.0, 1.0));
	// The gaps between strands are dark.
	c *= mix(mix(0.40, 1.15, s.g), 1.15, stray);
	ALBEDO = c * mix(1.0, 0.45, wetted);
	strand = normalize(BINORMAL + (FRONT_FACING ? NORMAL : -NORMAL) * (s.r - 0.5) * 0.30);
	// Strips are seen from both sides but always lit as the surface of the head of hair.
	NORMAL = normalize(mix(FRONT_FACING ? NORMAL : -NORMAL, VIEW, stray * 0.75));
	ROUGHNESS = mix(0.52, 0.30, wetted);
	AO = mix(0.55, 1.0, s.g);
	AO_LIGHT_AFFECT = 0.35;
	SPECULAR = 0.35;
}

float lobe(vec3 t, vec3 h, float width) {
	float d = dot(t, h);
	return exp(-d * d / (width * width));
}

void light() {
	vec3 l = LIGHT;
	float nl = dot(NORMAL, l);
	// Light wraps round a head of hair rather than stopping at an edge.
	float wrap = clamp((nl + 0.35) / 1.35, 0.0, 1.0);
	float sin_tl = sqrt(max(1.0 - pow(dot(strand, l), 2.0), 0.0));
	float d = wrap * mix(1.0, sin_tl, 0.6);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * d / PI;
	vec3 h = normalize(l + VIEW);
	float facing = clamp(nl * 2.0 + 0.4, 0.0, 1.0);
	float tight = mix(1.0, 0.6, wetted);
	float first = lobe(normalize(strand + NORMAL * 0.09), h, 0.115 * tight);
	float second = lobe(normalize(strand - NORMAL * 0.12), h, 0.26);
	vec3 spec = shine * first * mix(0.055, 0.22, wetted) + ALBEDO * second * 0.85;
	// Through thin hair against the light.
	float through = pow(clamp(dot(-VIEW, l), 0.0, 1.0), 6.0) * 0.5;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * (spec * facing + ALBEDO * through) * SPECULAR_AMOUNT;
}
