#[compute]
#version 450
// One 1/60 s step for every plant in the world. Each is a damped spring rooted
// in the ground (or a pendulum on a hook) that the travelling wind leans on and
// the player's body pushes aside.
layout(local_size_x = 64) in;
struct Plant {
	vec4 root;    // where it is rooted, and how tall it stands (negative hangs down)
	vec4 body;    // swings a second, damping, how far a gust bends it, how much wind reaches it
	vec4 more;    // foliage radius, kind, how readily it leans from a body, indoors
	vec4 shape;   // for the vertex shader
};
struct State { vec4 motion; vec4 mood; };
layout(set = 0, binding = 0, std430) restrict readonly buffer Plants { Plant plants[]; };
layout(set = 0, binding = 1, std430) restrict buffer States { State states[]; };
layout(set = 0, binding = 2, std430) restrict readonly buffer Scene {
	vec4 body;         // the player's feet, and height
	vec4 motion;       // velocity, and radius
	vec4 feet[2];      // where each foot is pressing, and how hard
	vec4 wind_origin;  // x, z, and the direction gusts travel
	vec4 wind_clock;   // sample index of the present, samples a second, pace, time
	vec4 puffs[16];    // pairs: where and how far, then strength, one plant only, unused
	vec4 vents[16];    // pairs: open doors, and which way they blow
	vec4 wind[90];     // two samples each
} scene;
layout(set = 0, binding = 3, rgba16f) uniform restrict writeonly image2D result;
layout(push_constant, std430) uniform Params { int count; int puffs; int vents; int first; int last; float dt; float fire_x; float fire_z; } p;
const int PER_ROW = 128;

float hash(vec3 v) { return fract(sin(dot(v, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float noise(vec3 v) {
	vec3 i = floor(v), f = v - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z) * 2.0 - 1.0;
}
vec2 wind_sample(int i) {
	vec4 w = scene.wind[i / 2];
	return i % 2 == 0 ? w.xy : w.zw;
}
vec2 wind_at(vec3 at) {
	vec2 way = scene.wind_origin.zw;
	float late = dot(at.xz - scene.wind_origin.xy, way) / scene.wind_clock.z;
	float i = clamp(scene.wind_clock.x - late * scene.wind_clock.y, 0.0, 178.9);
	vec2 w = mix(wind_sample(int(i)), wind_sample(int(i) + 1), fract(i));
	// Smaller eddies ride along with the gusts.
	vec2 q = at.xz - way * scene.wind_clock.z * scene.wind_clock.w;
	float e = noise(vec3(q * 0.55, scene.wind_clock.w * 0.35)), k = noise(vec3(q * 0.35 + 40.0, scene.wind_clock.w * 0.25));
	float c = cos(k * 0.7), s = sin(k * 0.7);
	return mat2(c, s, -s, c) * w * (1.0 + 0.75 * e);
}

void main() {
	uint i = gl_GlobalInvocationID.x;
	if (i >= uint(p.count)) return;
	Plant plant = plants[i];
	vec4 s = states[i].motion, m = states[i].mood;
	float tall = abs(plant.root.w);
	if (tall <= 0.0) return;
	float own = 6.2832 * plant.body.x;
	vec2 wind = plant.body.w > 0.0 ? wind_at(plant.root.xyz) * plant.body.w : vec2(0.0);
	bool indoors = plant.more.w > 0.5;

	// Draughts reach in from open doors.
	if (indoors) {
		for (int v = 0; v < p.vents; v++) {
			vec4 door = scene.vents[v * 2], way = scene.vents[v * 2 + 1];
			vec3 d = plant.root.xyz - door.xyz;
			float reach = exp(-dot(d, d) / 9.0) * door.w * step(abs(d.y), 2.6);
			float puff = 0.45 + 0.55 * noise(vec3(scene.wind_clock.w * 0.7, float(v) * 7.0, d.x));
			wind += (way.xy * 0.6 + normalize(d.xz + 1e-4) * 0.4) * reach * puff * way.z;
		}
	}
	// Whoever walks past drags some air along.
	vec3 low = plant.root.w < 0.0 ? plant.root.xyz - vec3(0.0, tall, 0.0) : plant.root.xyz;
	vec2 off = (plant.root.xz + s.xy * tall * 0.5) - scene.body.xz;
	float dist = length(off);
	float overlap = min(low.y + tall, scene.body.y + scene.body.w) - max(low.y, scene.body.y);
	float side = smoothstep(-0.25, 0.1, overlap);
	float wake = plant.more.x + 0.65;
	wind += scene.motion.xy * 0.42 * exp(-dist * dist / (wake * wake)) * side;

	float force = length(wind);
	vec2 target = wind * (0.35 + 0.65 * force) * plant.body.z;
	vec2 pull = own * own * (target - s.xy) - 2.0 * plant.body.y * own * (1.0 + 0.4 * force) * s.zw;

	// The body itself pushes the whole plant over.
	float shove = 0.0;
	float room = plant.more.x * 0.65 + scene.motion.w;
	if (side > 0.5 && dist < room) {
		vec2 n = dist > 0.03 ? off / dist : normalize(scene.motion.xy + vec2(0.01, 0.0));
		float need = min((room - dist) / max(tall, 0.25), 1.0) * plant.more.z;
		pull += n * max(need - dot(s.xy, n), 0.0) * 500.0 * min(1.0, plant.more.z * 4.0);
		pull -= s.zw * 9.0;
		shove = min(1.0, (room - dist) * 4.0) * min(length(scene.motion.xy), 4.0);
	}
	s.zw += pull * p.dt;

	// Sudden blows: a landing, a splash, a hand through the leaves.
	if (p.first == 1) {
		for (int q = 0; q < p.puffs; q++) {
			vec4 at = scene.puffs[q * 2], how = scene.puffs[q * 2 + 1];
			if (how.y > 0.5) {
				if (int(how.y + 0.5) == int(i)) { s.zw += how.zw * how.x; m.w = max(m.w, 0.9); }
				continue;
			}
			vec2 d = plant.root.xz - at.xz;
			float dy = clamp(at.y, low.y, low.y + tall) - at.y;
			float hit = how.x * exp(-(dot(d, d) + dy * dy * 2.0) / (at.w * at.w));
			if (hit < 0.002) continue;
			s.zw += normalize(d + 1e-4) * hit * clamp(plant.body.z * 6.0, 0.02, 1.6);
			m.w = max(m.w, min(hit, 1.0));
		}
	}
	s.xy += s.zw * p.dt;
	float far = length(s.xy);
	if (far > 1.1) { s.xy *= 1.1 / far; s.zw *= 0.6; }

	// Feet flatten what is short enough to be stood on; it lifts again slowly.
	float press = 0.0;
	if (tall < 0.9 && plant.root.w > 0.0 && !indoors) {
		for (int f = 0; f < 2; f++) {
			vec4 foot = scene.feet[f];
			float d = distance(foot.xz, plant.root.xz);
			press = max(press, foot.w * smoothstep(0.20, 0.09, d) * step(abs(foot.y - plant.root.y), 0.25));
		}
		press *= smoothstep(0.9, 0.35, tall);
	}
	m.y = press > m.y ? mix(m.y, press, 1.0 - exp(-p.dt * 22.0)) : max(m.y - p.dt * (0.015 + 0.16 * m.y * m.y), press);

	// How restless the leaves are: wind, being brushed, or the stem still swinging.
	m.w = max(m.w * exp(-p.dt * 1.5), min(shove * 0.45, 1.3));
	float rouse = min(force, 1.6) * (0.65 + 0.35 * noise(vec3(plant.root.xz * 0.7, scene.wind_clock.w * 1.1))) + m.w + min(length(s.zw) * 0.35, 0.8);
	m.x += (rouse - m.x) * (1.0 - exp(-p.dt * (rouse > m.x ? 7.0 : 1.6)));
	m.z = indoors ? 0.12 : 1.0;
	if (any(isnan(s)) || any(isnan(m))) { s = vec4(0.0); m = vec4(0.0); }
	states[i].motion = s;
	states[i].mood = m;
	if (p.last == 1) {
		ivec2 cell = ivec2(int(i) % PER_ROW * 2, int(i) / PER_ROW);
		imageStore(result, cell, s);
		imageStore(result, cell + ivec2(1, 0), m);
	}
}
