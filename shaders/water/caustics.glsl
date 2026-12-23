#[compute]
#version 450
// Light focused by the surface onto the pool floor. For each spot on the floor it
// finds where the light entered, and how much the surface squeezed the beam there.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D surface;
layout(set = 0, binding = 1, rgba16f) uniform restrict writeonly image2D caustic;
layout(push_constant, std430) uniform Params { vec2 origin; float dx; float reach; } p;

vec2 slope(vec2 uv) { return textureLod(surface, uv, 0.0).gb; }

float focus(vec2 uv, vec2 texel, float reach) {
	vec2 q = uv;
	for (int i = 0; i < 4; i++) q = mix(q, uv + slope(q) * reach / p.dx * texel, 0.8);
	vec2 e = texel * 1.0;
	vec2 gx = (slope(q + vec2(e.x, 0.0)) - slope(q - vec2(e.x, 0.0))) / (2.0 * p.dx);
	vec2 gz = (slope(q + vec2(0.0, e.y)) - slope(q - vec2(0.0, e.y))) / (2.0 * p.dx);
	float det = (1.0 - reach * gx.x) * (1.0 - reach * gz.y) - reach * reach * gx.y * gz.x;
	return min(1.0 / max(abs(det), 0.09), 9.0);
}

void main() {
	ivec2 c = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = imageSize(caustic);
	if (any(greaterThanEqual(c, size))) return;
	vec2 uv = (vec2(c) + 0.5) / vec2(size);
	vec2 texel = 1.0 / vec2(textureSize(surface, 0));
	// Red, green and blue bend by slightly different amounts.
	imageStore(caustic, c, vec4(focus(uv, texel, p.reach * 0.992), focus(uv, texel, p.reach), focus(uv, texel, p.reach * 1.009), 1.0));
}
