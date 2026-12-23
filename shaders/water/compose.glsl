#[compute]
#version 450
// Adds a gentle ambient swell to the simulated surface and stores what the water
// shaders need: r = height, gb = slope, a = foam.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D state;
layout(set = 0, binding = 1, rgba16f) uniform restrict writeonly image2D surface;
layout(set = 0, binding = 2) uniform sampler2D field;
layout(push_constant, std430) uniform Params { vec2 origin; float dx; float time; float swell; float pad0; float pad1; float pad2; } p;

// direction (radians), wavelength (m), height (m)
const vec3 WAVES[9] = vec3[](
	vec3(0.35, 1.70, 0.0042), vec3(1.25, 1.12, 0.0030), vec3(-0.55, 0.83, 0.0023),
	vec3(2.20, 0.61, 0.0015), vec3(0.85, 0.47, 0.0012), vec3(-1.35, 0.36, 0.0008),
	vec3(2.85, 0.29, 0.0006), vec3(1.75, 0.23, 0.0004), vec3(-2.30, 0.18, 0.0003));

float h(ivec2 c, float own) {
	return texelFetch(field, c, 0).r > 0.5 ? texelFetch(state, c, 0).r : own;
}

void main() {
	ivec2 c = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = textureSize(state, 0);
	if (any(greaterThanEqual(c, size))) return;
	vec4 s = texelFetch(state, c, 0);
	vec2 slope = vec2(h(c + ivec2(1, 0), s.r) - h(c - ivec2(1, 0), s.r), h(c + ivec2(0, 1), s.r) - h(c - ivec2(0, 1), s.r)) / (2.0 * p.dx);
	float height = s.r;
	vec2 at = p.origin + (vec2(c) + 0.5) * p.dx;
	for (int i = 0; i < 9; i++) {
		vec3 w = WAVES[i];
		float k = 6.2831853 / w.y;
		// Deep-water dispersion with surface tension: short and long waves travel at their own speeds.
		float omega = sqrt(9.81 * k + 7.4e-5 * k * k * k);
		vec2 d = vec2(cos(w.x), sin(w.x));
		float phase = k * dot(d, at + 0.05 * vec2(sin(at.y * 1.3 + p.time * 0.2), cos(at.x * 1.1))) - omega * p.time + float(i) * 1.9;
		height += p.swell * w.z * sin(phase);
		slope += p.swell * w.z * k * cos(phase) * d;
	}
	imageStore(surface, c, vec4(height, slope, s.b));
}
