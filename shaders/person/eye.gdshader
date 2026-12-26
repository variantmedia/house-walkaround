shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// An eye: the iris sits behind a clear dome, so it shifts and refracts as you move past, and the lids shade the white.
#include "res://shaders/person/person.gdshaderinc"
uniform sampler2D eye_tex : source_color, filter_linear_mipmap_anisotropic; // a: 1 over the iris
uniform float iris = 0.1975;   // radius on the texture
uniform float deep = 0.050;
instance uniform float pupil = 1.0;   // over 1 wide in the dark
instance uniform float lid = 0.0;     // how far closed, for the shadow of the lashes

void fragment() {
	if (!IN_SHADOW_PASS && faded(FRAGCOORD.xy)) {
		discard;
	}
	vec2 p = UV - 0.5;
	float r = length(p);
	float inside = smoothstep(iris * 1.04, iris * 0.78, r);
	// Look through the cornea: slide the picture along the view direction.
	vec3 v = normalize(vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.25)));
	vec2 q = p - vec2(v.x, -v.y) / v.z * deep * inside * (1.0 - r / iris * 0.6);
	float k = length(q) / iris;
	// Widen or narrow the pupil by stretching the iris.
	float s = k < 1.0 ? pow(max(k, 1e-3), 1.0 / max(pupil, 0.3)) : k;
	q *= s / max(k, 1e-3);
	vec3 c = texture(eye_tex, q + 0.5).rgb;
	// Light gathers on the far side of the iris.
	c *= mix(1.0, 1.30, inside * clamp(0.5 - dot(p, v.xy) * 3.0, 0.0, 1.0));
	// The upper lid and its lashes shade the top of the eye; the lids shade the corners and the lower edge a little.
	float top = smoothstep(0.020, -0.105, p.y + 0.030 - lid * 0.30);
	float shade = mix(1.0, 0.30, top) * mix(1.0, 0.50, smoothstep(0.17, 0.40, abs(p.x))) * mix(1.0, 0.78, smoothstep(0.10, 0.21, p.y));
	ALBEDO = c * mix(shade, 1.0, 0.15);
	// The white is wet but not quite smooth; the cornea is glass.
	ROUGHNESS = mix(0.20, 0.05, inside);
	SPECULAR = mix(0.40, 0.55, inside);
	SSS_STRENGTH = 0.15 * (1.0 - inside);
	AO = shade;
	AO_LIGHT_AFFECT = 0.55;
}
