shader_type spatial;
render_mode specular_disabled;
// An eye for Balanced and High, after eye.gdshader. One surface does the work of two: what is seen through the cornea is
// bent and slides over the iris, which lies behind it in a shallow bowl, while the shine stays on the outside. Every
// bright point is a lamp, the fire, or the room: none is painted on.
#include "res://shaders/person/fire_glint.gdshaderinc"
#include "res://shaders/person/fine_light.gdshaderinc"
uniform sampler2D eye_tex : source_color, filter_linear_mipmap_anisotropic; // a: 1 over the iris
uniform float iris = 0.1975;   // radius on the texture
uniform float deep = 0.034;    // how far the iris lies behind the cornea, on the texture
uniform float hole = 0.335;    // the pupil in ordinary light, as a part of the iris
uniform float rich = 1.15;     // how much light the iris gives back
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
	inside = smoothstep(iris * 1.05, iris * 0.86, r);
	at = p / iris;
	across = TANGENT;
	down = -BINORMAL;
	// Bent on its way in, the line of sight meets the iris a little to one side of where it met the cornea.
	vec3 v = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.2));
	vec3 bent = normalize(vec3(v.xy / 1.376, sqrt(max(1.0 - dot(v.xy, v.xy) / 1.893, 0.05))));
	float bowl = clamp(1.0 - r / iris, 0.0, 1.0);
	vec2 q = p - vec2(bent.x, -bent.y) / bent.z * deep * sqrt(bowl) * 1.25;
	float k = length(q) / iris;
	// The pupil opens and shuts, and the iris is drawn together or stretched round it.
	float edge = clamp(hole * pupil, 0.16, 0.62);
	float s = k < 1.0 ? mix(0.335, 1.0, clamp((k - edge) / (1.0 - edge), 0.0, 1.0)) : k;
	vec3 c = texture(eye_tex, q * s / max(k, 1e-3) + 0.5).rgb;
	float soft = max(fwidth(k), 0.03);
	float open = smoothstep(edge - soft, edge + soft * 1.3, k);
	c = mix(vec3(0.0035, 0.0030, 0.0030), c * mix(1.0, rich, inside), mix(1.0, open, step(k, 1.0)));
	// The upper lid and its lashes shade the top of the eye; the lids shade the corners and the lower edge a little.
	float top = smoothstep(0.004, -0.120, p.y + 0.022 - lid * 0.30);
	shade = mix(1.0, 0.30, top) * mix(1.0, 0.46, smoothstep(0.17, 0.40, abs(p.x))) * mix(1.0, 0.80, smoothstep(0.10, 0.21, p.y));
	// Never paper white: it is always a little in the shade of the face round it.
	ALBEDO = c * mix(vec3(0.80, 0.775, 0.765), vec3(1.0), inside);
	// The white is wet but not quite smooth; the cornea is glass.
	ROUGHNESS = mix(0.26, 0.10, inside);
	SPECULAR = mix(0.5, 0.62, inside);
	SSS_STRENGTH = 0.12 * (1.0 - inside);
	AO = mix(shade, 1.0, inside * 0.25);
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = glint(VERTEX, NORMAL, VIEW, INV_VIEW_MATRIX) * mix(0.30, 0.9, inside) * mix(1.0, 0.25, top);
}

float spot(float nh, float rough) {
	float a = rough * rough;
	float a2 = a * a;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	return a2 / (PI * d * d) * 0.25;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	vec3 lit = eased(LIGHT_COLOR) * ATTENUATION;
	// The white is soft and lets light round it; over the iris the dome gathers light onto the far side.
	float white = clamp((nl + 0.25) / 1.25, 0.0, 1.0);
	vec2 from = vec2(dot(LIGHT, across), dot(LIGHT, down));
	float gathered = clamp(-dot(at, from), 0.0, 1.0);
	float coloured = clamp((nl + 0.45) / 1.45, 0.0, 1.0) * (0.90 + 2.1 * gathered * gathered);
	DIFFUSE_LIGHT += lit * mix(white, coloured, inside) * mix(shade, 1.0, 0.12 + 0.18 * inside) / PI;
	// A lamp has a size, so its picture in the eye does too: a hard point with a small soft body.
	vec3 h = normalize(LIGHT + VIEW);
	float nh = max(dot(NORMAL, h), 0.0);
	float f = 0.030 + 0.970 * pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0);
	float s = mix(min(spot(nh, ROUGHNESS), 24.0), min(spot(nh, 0.115), 60.0) + min(spot(nh, 0.17), 30.0), inside);
	SPECULAR_LIGHT += lit * s * f * smoothstep(0.0, 0.2, nl) * mix(shade, 1.0, inside * 0.7);
}
