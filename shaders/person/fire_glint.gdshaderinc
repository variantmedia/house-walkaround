// The fire she is looking at, seen in her eyes: a small bright picture of it, bent by the curve of the eye and
// flickering in time with the real one. scripts/person/person.gd says where the fire is and how high it burns.
#include "res://shaders/person/person.gdshaderinc"
instance uniform vec3 fire_at = vec3(0.0);  // the middle of the flames, in the world
instance uniform float fire_glow = 0.0;     // 0 no fire near, 1 its usual blaze

vec3 glint(vec3 vertex, vec3 normal, vec3 view, mat4 to_world) {
	if (fire_glow < 0.01) {
		return vec3(0.0);
	}
	vec3 here = (to_world * vec4(vertex, 1.0)).xyz;
	vec3 r = normalize((to_world * vec4(reflect(-view, normal), 0.0)).xyz);
	vec3 way = fire_at - here;
	float far = length(way);
	way /= far;
	float ahead = dot(r, way);
	if (ahead < 0.15) {
		return vec3(0.0);
	}
	vec3 side = normalize(cross(way, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(side, way);
	// Where on the fire this part of the eye looks, in metres. It is drawn rather larger than life, or it would be lost.
	vec2 q = vec2(dot(r, side), dot(r, up)) / ahead * far * 0.52;
	float t = game_time;
	float light = 0.0;
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		float tall = 0.30 + 0.16 * sin(t * (3.1 + k * 1.3) + k * 2.1) * sin(t * (1.7 + k * 0.6) + k) + 0.10 * fire_glow - 0.06 * abs(k - 1.0);
		float x = q.x - (k - 1.0) * 0.17 - 0.05 * sin(q.y * 9.0 - t * (5.0 + k) + k * 2.0) * smoothstep(-0.2, 0.3, q.y);
		float h = clamp((q.y + 0.20) / tall, 0.0, 1.0);
		float wide = 0.105 * (1.0 - h * h) + 0.012;
		light = max(light, exp(-pow(x / wide, 2.0)) * smoothstep(-0.26, -0.16, q.y) * smoothstep(1.0, 0.55, h));
	}
	// The glowing bed under it, and the light it throws on the stone round it.
	float bed = exp(-pow(q.x / 0.30, 2.0) - pow((q.y + 0.24) / 0.07, 2.0));
	float around = exp(-dot(q, q) * 3.2);
	float bounce = 0.035 + 0.965 * pow(1.0 - clamp(dot(normal, view), 0.0, 1.0), 5.0);
	vec3 seen = mix(vec3(1.0, 0.34, 0.06), vec3(1.0, 0.72, 0.36), light) * light * 26.0 + vec3(1.0, 0.27, 0.05) * (bed * 5.0 + around * 1.1);
	return seen * bounce * min(fire_glow, 1.6);
}
