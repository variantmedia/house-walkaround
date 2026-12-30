#[compute]
#version 450
// The space around the player as a sheet of springs, 4 cm apart. A body pushes
// it aside; it springs back past where it began and settles. Leaves read how
// far their own spot has moved, so each parts round a leg and swings back.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0, std430) restrict readonly buffer Before { vec4 before[]; };
layout(set = 0, binding = 1, std430) restrict writeonly buffer After { vec4 after[]; };
layout(set = 0, binding = 2, rgba16f) uniform restrict writeonly image2D result;
layout(push_constant, std430) uniform Params { vec2 body; vec2 speed; ivec2 centre; ivec2 was; vec4 puff; int size; float dx; float dt; float on; vec4 hands[2]; } p;

int at(ivec2 c) { c = (c + p.size) % p.size; return c.y * p.size + c.x; }

void main() {
	ivec2 c = ivec2(gl_GlobalInvocationID.xy);
	// The sheet wraps: each cell stands for the nearest matching spot to the player.
	ivec2 here = c + p.size * ivec2(floor(vec2(p.centre - c) / float(p.size) + 0.5));
	ivec2 then = c + p.size * ivec2(floor(vec2(p.was - c) / float(p.size) + 0.5));
	vec4 s = before[at(c)];
	if (here != then) s = vec4(0.0);
	vec2 mean = 0.25 * (before[at(c + ivec2(1, 0))].xy + before[at(c - ivec2(1, 0))].xy + before[at(c + ivec2(0, 1))].xy + before[at(c - ivec2(0, 1))].xy);
	vec2 rest = (vec2(here) + 0.5) * p.dx;
	const float W = 6.2832 * 1.55;
	s.zw += (-W * W * s.xy - 2.0 * 0.15 * W * s.zw + 160.0 * (mean - s.xy)) * p.dt;
	vec2 off = rest - p.body;
	float d = length(off);
	const float R = 0.52;
	if (p.on > 0.0 && d < R) {
		float pace = length(p.speed);
		// Straight ahead leaves are carried along; to the sides they are shouldered away.
		vec2 n = d > 0.02 ? off / d : vec2(1.0, 0.0);
		float need = 0.34 * (1.0 - d / R) * (1.0 + 0.5 * (1.0 - d / R)) * p.on;
		float has = dot(s.xy, n);
		if (has < need) {
			s.xy += n * (need - has) * 0.35;
			s.zw -= n * min(dot(s.zw, n), 0.0);
		}
		s.zw += (p.speed * 0.5 - s.zw) * min(1.0, pace) * (1.0 - d / R) * 0.12;
	}
	// A hand she holds out goes in among them: where it is, how far it is out, and how fast it goes.
	for (int h = 0; h < 2; h++) {
		vec2 o = rest - p.hands[h].xy;
		float far_ = length(o);
		const float ROOM = 0.17;
		if (p.hands[h].z <= 0.0 || far_ >= ROOM) continue;
		vec2 n = far_ > 0.01 ? o / far_ : vec2(1.0, 0.0);
		float need = 0.13 * (1.0 - far_ / ROOM) * p.hands[h].z;
		float has = dot(s.xy, n);
		if (has < need) {
			s.xy += n * (need - has) * 0.4;
			s.zw -= n * min(dot(s.zw, n), 0.0);
		}
	}
	if (p.puff.w > 0.0) {
		vec2 q = rest - p.puff.xy;
		s.zw += normalize(q + 1e-4) * p.puff.w * exp(-dot(q, q) / (p.puff.z * p.puff.z));
	}
	s.xy += s.zw * p.dt;
	float far = length(s.xy);
	if (far > 0.45) s.xy *= 0.45 / far;
	s.zw = clamp(s.zw, vec2(-6.0), vec2(6.0));
	after[at(c)] = s;
	imageStore(result, c, s);
}
