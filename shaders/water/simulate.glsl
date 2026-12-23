#[compute]
#version 450
// One 1/60 s step of the wave equation on a real basin outline. Waves reflect
// off the walls, and foam drifts with the solved currents and fades.
// State: r = height (m), g = vertical speed (m/s), b = foam (0..1).
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D previous;
layout(set = 0, binding = 1, rgba16f) uniform restrict writeonly image2D next;
layout(set = 0, binding = 2) uniform sampler2D field;   // r = inside, gb = current
struct Push { vec4 place; vec4 force; };                // x, z, radius, height | speed, foam, unused, unused
layout(set = 0, binding = 3, std430) restrict readonly buffer Pushes { Push list[32]; } pushes;
layout(push_constant, std430) uniform Params { vec2 origin; float dx; float dt; float wave_speed; float damping; float foam_life; int count; float time; float pad0; float pad1; float pad2; } p;

float neighbour(ivec2 c, ivec2 o, float own) {
	ivec2 q = c + o;
	return texelFetch(field, q, 0).r > 0.5 ? texelFetch(previous, q, 0).r : own;
}

void main() {
	ivec2 c = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = textureSize(previous, 0);
	if (any(greaterThanEqual(c, size))) return;
	vec4 f = texelFetch(field, c, 0);
	if (f.r < 0.5 || any(lessThan(c, ivec2(1))) || any(greaterThanEqual(c, size - 1))) {
		imageStore(next, c, vec4(0.0));
		return;
	}
	vec4 s = texelFetch(previous, c, 0);
	float sides = neighbour(c, ivec2(1, 0), s.r) + neighbour(c, ivec2(-1, 0), s.r) + neighbour(c, ivec2(0, 1), s.r) + neighbour(c, ivec2(0, -1), s.r);
	float corners = neighbour(c, ivec2(1, 1), s.r) + neighbour(c, ivec2(-1, 1), s.r) + neighbour(c, ivec2(1, -1), s.r) + neighbour(c, ivec2(-1, -1), s.r);
	float curve = (4.0 * sides + corners - 20.0 * s.r) / (6.0 * p.dx * p.dx);
	float speed = (s.g + curve * p.wave_speed * p.wave_speed * p.dt) * p.damping;
	float height = (s.r + speed * p.dt) * 0.9994;

	vec2 current = f.gb * 2.0 - 1.0;
	// Small eddies, stronger where the water runs faster, fray the foam into patches.
	vec2 e = (p.origin + vec2(c) * p.dx) * 6.5;
	float t = p.time;
	vec2 eddy = vec2(cos(e.y + 1.3 * sin(e.x * 0.6 + t * 0.9)) + 0.7 * cos(e.y * 2.3 - t * 1.7 + e.x), sin(e.x + 1.4 * cos(e.y * 0.7 - t * 0.8)) + 0.7 * sin(e.x * 2.1 + t * 1.5 - e.y));
	current += eddy * (0.02 + 0.20 * length(current));
	vec2 uv = (vec2(c) + 0.5 - current * p.dt / p.dx) / vec2(size);
	float foam = textureLod(previous, uv, 0.0).b * exp(-p.dt / p.foam_life);
	foam += max(abs(speed) - 0.16, 0.0) * p.dt * 1.5;

	vec2 at = p.origin + (vec2(c) + 0.5) * p.dx;
	for (int i = 0; i < p.count; i++) {
		vec4 a = pushes.list[i].place, b = pushes.list[i].force;
		vec2 d = (at - a.xy) / a.z;
		float q = dot(d, d);
		if (q > 7.0) continue;
		float g = exp(-q);
		// A dip with a raised collar, so no water is created or lost.
		height += a.w * (1.0 - q) * g;
		speed += b.x * (1.0 - q) * g;
		foam += b.y * g;
	}
	imageStore(next, c, vec4(clamp(height, -0.35, 0.35), clamp(speed, -4.0, 4.0), clamp(foam, 0.0, 1.0), 1.0));
}
