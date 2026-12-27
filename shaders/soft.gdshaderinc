// Cushions, quilts and beanbags that give under her. Looks just like the plain material it stands in for until
// something presses on it. scripts/world/cushions.gd says where her hips, thighs and back are, as capsules, and the
// cloth lies on whichever side of them it is pushed to: the dent is her own shape, wherever she sits.
//
// CUSTOM0 is the way the surface faces, shared by every vertex at the same place, so seams don't come apart.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 colour = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform float normal_scale = 1.0;
uniform float roughness = 1.0;
uniform float metallic = 0.0;
uniform vec4 rough_from = vec4(0.0);  // which channel of orm_tex, or none
uniform vec4 metal_from = vec4(0.0);
uniform float shade = 0.0;            // 1 if its red channel is shade in the hollows
uniform float tinted = 0.0;           // 1 if vertex colours count

const int PARTS = 5;                  // hips, two thighs, small of the back, shoulders
const int SEATED = 3;                 // the first of them press down, the rest back
uniform vec4 now_from[PARTS];         // one end and the radius: where she is
uniform vec4 now_to[PARTS];
uniform vec3 now_back = vec3(0.0, 0.0, -1.0);
const int DENTS = 2;
uniform vec4 was_from[DENTS * PARTS]; // where she was when she got up from the last seats
uniform vec4 was_to[DENTS * PARTS];
uniform vec3 was_back[DENTS];
uniform float now_deep = 0.1;          // how far the seat can give before she is on the wood
uniform float was_deep[DENTS];
uniform float was[DENTS];             // how much of each is left

varying vec3 place;                   // before it gives
varying vec3 faces;
varying vec3 flat_normal;

// How far a point has to move along a way to be clear of one part of her. Below 0 if it is clear already.
// Cloth can't follow a curve right round, so past the widest part it runs off straight.
float reach_past(vec3 p, vec3 way, vec4 from, vec3 to) {
	vec3 along = to - from.xyz;
	vec3 level = along - way * dot(along, way);
	vec3 off = p - from.xyz;
	vec3 aside = off - way * dot(off, way);
	float h = clamp(dot(aside, level) / max(dot(level, level), 1e-6), 0.0, 1.0);
	float s = length(aside - level * h) / from.w;
	float round_ = s < 1.0 ? 1.0 - 0.5 * s * s : 1.5 - s;
	return dot(from.xyz + along * h - p, way) + from.w * round_;
}

float blend_max(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.0) / k;
	return max(a, b) + h * h * k * 0.25;
}

// Eases in before she touches it, as stuffing does, and lets go of what is far above her: that is the back of the seat, not the seat.
float give(float past, float deep) {
	float d = 0.5 * (past + sqrt(past * past + 0.0004));
	float most = -blend_max(-d, -deep, 0.02);
	return max(most, 0.0) * smoothstep(-0.10, -0.01, past) * (1.0 - smoothstep(deep + 0.05, deep + 0.09, past));
}

float yields(vec3 way, vec3 n) {
	return smoothstep(0.0, 0.55, -dot(n, way));
}

float now_dent(vec3 p, vec3 way, float deep, int first, int last) {
	float most = -1.0;
	for (int i = first; i < last; i++) {
		most = blend_max(most, reach_past(p, way, now_from[i], now_to[i].xyz), 0.035);
	}
	return give(most, deep);
}

float was_dent(vec3 p, vec3 way, float deep, int first, int last) {
	float most = -1.0;
	for (int i = first; i < last; i++) {
		most = blend_max(most, reach_past(p, way, was_from[i], was_to[i].xyz), 0.035);
	}
	return give(most, deep);
}

const vec3 DOWN = vec3(0.0, -1.0, 0.0);

vec3 pushed(vec3 p, vec3 n) {
	float seat = now_dent(p, DOWN, now_deep, 0, SEATED);
	vec3 rest = now_back * now_dent(p, now_back, now_deep, SEATED, PARTS) * yields(now_back, n);
	for (int d = 0; d < DENTS; d++) {
		if (was[d] > 0.0) {
			seat = max(seat, was[d] * was_dent(p, DOWN, was_deep[d], d * PARTS, d * PARTS + SEATED));
			vec3 left = was_back[d] * (was[d] * was_dent(p, was_back[d], was_deep[d], d * PARTS + SEATED, (d + 1) * PARTS) * yields(was_back[d], n));
			rest = dot(left, left) > dot(rest, rest) ? left : rest;
		}
	}
	return DOWN * seat * yields(DOWN, n) + rest;
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	faces = normalize(MODEL_NORMAL_MATRIX * CUSTOM0.xyz);
	flat_normal = MODEL_NORMAL_MATRIX * NORMAL;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(place + pushed(place, faces), 1.0)).xyz;
}

void fragment() {
	vec2 at = UV * uv_scale;
	vec4 orm = texture(orm_tex, at);
	ALBEDO = texture(albedo_tex, at).rgb * colour.rgb * mix(vec3(1.0), COLOR.rgb, tinted);
	ROUGHNESS = roughness * (dot(rough_from, vec4(1.0)) > 0.0 ? dot(orm, rough_from) : 1.0);
	METALLIC = metallic * (dot(metal_from, vec4(1.0)) > 0.0 ? dot(orm, metal_from) : 1.0);
	AO = mix(1.0, orm.r, shade);
	NORMAL_MAP = texture(normal_tex, at).rgb;
	NORMAL_MAP_DEPTH = normal_scale;
	// The slope of the dent, worked out here so that it is smooth however coarse the mesh.
	vec3 n = normalize(faces);
	const float D = 0.006;
	vec3 here = pushed(place, n);
	float deep = length(here);
	if (deep > 0.0004) {
		vec3 t = normalize(abs(n.y) < 0.9 ? cross(n, vec3(0.0, 1.0, 0.0)) : cross(n, vec3(1.0, 0.0, 0.0)));
		vec3 b = cross(n, t);
		float dt = dot(here - pushed(place + t * D, n), n) / D;
		float db = dot(here - pushed(place + b * D, n), n) / D;
		// Cloth drawn in round the edge of a dent puckers.
		float pull = clamp(length(vec2(dt, db)) * 1.4, 0.0, 1.0) * smoothstep(0.0, 0.02, deep);
		vec2 q = vec2(dot(place, t), dot(place, b));
		float crease = sin(dot(q, vec2(95.0, 41.0)) + 2.2 * sin(q.y * 37.0)) * 0.10 * pull;
		vec3 slope = t * (dt + crease) + b * (db - crease * 0.5);
		vec3 flat_ = normalize(flat_normal) * (FRONT_FACING ? 1.0 : -1.0);
		vec3 view_n = normalize((VIEW_MATRIX * vec4(normalize(flat_ + slope), 0.0)).xyz);
		NORMAL = view_n;
		TANGENT = normalize(TANGENT - view_n * dot(TANGENT, view_n));
		BINORMAL = normalize(BINORMAL - view_n * dot(BINORMAL, view_n));
		AO *= 1.0 - 0.45 * smoothstep(0.004, 0.07, deep);
		AO_LIGHT_AFFECT = 0.5;
	}
}
