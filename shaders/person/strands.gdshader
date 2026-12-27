shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
// Single hairs: lashes, brows, down along the hairline, wisps and flyaways. A hair is thinner than a dot of the picture, and
// drawn at its true width it would come and go. So each is widened to a full dot and made as much paler as it was widened.
// UV: x from root to tip, y across. COLOR: its own colour, and in a half its width there, 1 being a tenth of a millimetre.
#include "res://shaders/person/person.gdshaderinc"
#include "res://shaders/person/fine_light.gdshaderinc"
uniform vec3 tint : source_color = vec3(1.0);
uniform float thick = 1.0;       // times its true width
uniform float least = 0.62;      // half the least width drawn, in dots
uniform float sheen = 1.0;
varying vec3 along;
varying float cover;

void vertex() {
	vec3 here = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dot_ = 2.0 * abs(here.z) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float half_ = COLOR.a * 0.0001;
	float want = max(half_ * thick, least * dot_);
	// Square to the hair and to the eye that sees it.
	vec3 eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 side = normalize(cross(TANGENT, eye - VERTEX));
	side *= sign(dot(side, BINORMAL) + 1e-6);
	VERTEX += side * (want - half_) * (UV.y * 2.0 - 1.0);
	cover = clamp(half_ * thick / want, 0.0, 1.0);
	along = normalize((MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
}

void fragment() {
	if (faded(FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = COLOR.rgb * tint;
	ALPHA = min(cover * 1.12, 1.0) * smoothstep(0.0, 0.05, UV.x);
	ROUGHNESS = 0.7;
	SPECULAR = 0.0;
}

void light() {
	vec3 lit = eased(LIGHT_COLOR) * ATTENUATION;
	float nl = clamp((dot(NORMAL, LIGHT) + 0.45) / 1.45, 0.0, 1.0);
	float across_ = sqrt(max(1.0 - pow(dot(along, LIGHT), 2.0), 0.0));
	DIFFUSE_LIGHT += lit * nl * mix(1.0, across_, 0.6) / PI;
	float d = dot(along, normalize(LIGHT + VIEW));
	SPECULAR_LIGHT += lit * ALBEDO * (exp(-d * d / 0.05) * 0.8 * nl + pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 4.0) * 0.8) * sheen;
}
