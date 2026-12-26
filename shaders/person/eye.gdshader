shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// An eye: the iris sits behind a clear dome, so it shifts and refracts as you move past, and the lids shade the white.
#include "res://shaders/person/person.gdshaderinc"
uniform sampler2D eye_tex : source_color, filter_linear_mipmap_anisotropic; // a: 1 over the iris
uniform float iris = 0.235;    // radius on the texture
uniform float deep = 0.060;
instance uniform float pupil = 1.0;   // over 1 wide in the dark
instance uniform float lid = 0.0;     // how far closed, for the shadow of the lashes

void fragment() {
	if (!IN_SHADOW_PASS && faded(FRAGCOORD.xy)) {
		discard;
	}
	vec2 p = UV - 0.5;
	float r = length(p);
	float inside = smoothstep(iris * 1.02, iris * 0.82, r);
	// Look through the cornea: slide the picture along the view direction.
	vec3 v = normalize(vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.25)));
	vec2 q = p - vec2(v.x, -v.y) / v.z * deep * inside * (1.0 - r / iris * 0.6);
	float k = length(q) / iris;
	// Widen or narrow the pupil by stretching the iris.
	float s = k < 1.0 ? pow(max(k, 1e-3), 1.0 / max(pupil, 0.3)) : k;
	q *= s / max(k, 1e-3);
	vec3 c = texture(eye_tex, q + 0.5).rgb;
	// Light gathers on the far side of the iris.
	c *= mix(1.0, 1.35, inside * clamp(0.5 - dot(p, v.xy) * 3.0, 0.0, 1.0));
	float shade = mix(1.0, 0.42, smoothstep(0.02, -0.30, UV.y - 0.36 - lid * 0.35)) * mix(1.0, 0.62, smoothstep(0.20, 0.46, r));
	ALBEDO = c * shade;
	ROUGHNESS = mix(0.16, 0.045, inside);
	SPECULAR = 0.55;
	SSS_STRENGTH = 0.12 * (1.0 - inside);
	AO = shade;
	AO_LIGHT_AFFECT = 0.4;
}
