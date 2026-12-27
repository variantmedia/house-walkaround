shader_type spatial;
render_mode specular_disabled;
// An eye: the iris lies flat behind a clear dome, so it shifts as you move past and lights up on the side away from
// the light, where the dome gathers it. The lids shade the white, and the dome shows a small picture of the fire.
#include "res://shaders/person/fire_glint.gdshaderinc"
uniform sampler2D eye_tex : source_color, filter_linear_mipmap_anisotropic; // a: 1 over the iris
uniform float iris = 0.1975;   // radius on the texture
uniform float deep = 0.050;
instance uniform float pupil = 1.0;   // over 1 wide in the dark
instance uniform float lid = 0.0;     // how far closed, for the shadow of the lashes
varying float inside;
varying float shade;
varying vec2 at;
varying vec3 across;
varying vec3 down;

void fragment() {
	if (!IN_SHADOW_PASS && faded(FRAGCOORD.xy)) {
		discard;
	}
	vec2 p = UV - 0.5;
	float r = length(p);
	inside = smoothstep(iris * 1.06, iris * 0.80, r);
	at = p / iris;
	across = TANGENT;
	down = -BINORMAL;
	// Look through the cornea: slide the picture along the view direction.
	vec3 v = normalize(vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.25)));
	vec2 q = p - vec2(v.x, -v.y) / v.z * deep * inside * (1.0 - r / iris * 0.6);
	float k = length(q) / iris;
	// Widen or narrow the pupil by stretching the iris.
	float s = k < 1.0 ? pow(max(k, 1e-3), 1.0 / max(pupil, 0.3)) : k;
	q *= s / max(k, 1e-3);
	vec3 c = texture(eye_tex, q + 0.5).rgb;
	// The upper lid and its lashes shade the top of the eye; the lids shade the corners and the lower edge a little.
	float top = smoothstep(0.020, -0.105, p.y + 0.030 - lid * 0.30);
	shade = mix(1.0, 0.24, top) * mix(1.0, 0.50, smoothstep(0.17, 0.40, abs(p.x))) * mix(1.0, 0.74, smoothstep(0.10, 0.21, p.y));
	// Never paper white: it is always a little in the shade of the face round it.
	ALBEDO = c * mix(vec3(0.74, 0.72, 0.71), vec3(1.0), inside);
	// The white is wet but not quite smooth; the cornea is glass.
	ROUGHNESS = mix(0.24, 0.115, inside);
	SPECULAR = 0.5;
	SSS_STRENGTH = 0.12 * (1.0 - inside);
	AO = shade;
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = glint(VERTEX, NORMAL, VIEW, INV_VIEW_MATRIX) * mix(0.30, 1.0, inside) * mix(1.0, 0.25, top);
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	// The white is soft and lets light round it; over the iris the dome bends light in from the side.
	float white = clamp((nl + 0.22) / 1.22, 0.0, 1.0);
	vec2 from = vec2(dot(LIGHT, across), dot(LIGHT, down));
	float gathered = clamp(-dot(at, from), 0.0, 1.0);
	float coloured = clamp((nl + 0.40) / 1.40, 0.0, 1.0) * (0.85 + 1.9 * gathered * gathered);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * mix(white, coloured, inside) * mix(shade, 1.0, 0.12) / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = max(dot(NORMAL, h), 0.0);
	float a = ROUGHNESS * ROUGHNESS;
	float a2 = a * a;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float f = 0.030 + 0.970 * pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * min(a2 / (PI * d * d) * 0.25, 60.0) * f * smoothstep(0.0, 0.2, nl) * mix(shade, 1.0, inside * 0.6);
}
