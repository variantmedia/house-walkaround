#[versions]
voxelize = "#define VOXELIZE";
advect = "#define ADVECT";
curl = "#define CURL";
react = "#define REACT";
wood = "#define WOOD";
divergence = "#define DIVERGENCE";
pressure = "#define PRESSURE";
project = "#define PROJECT";
light = "#define LIGHT";
show = "#define SHOW";
measure = "#define MEASURE";

#[compute]
#version 450
#VERSION_DEFINES
// A small fire solved from first principles, 60 steps a second.
//   gas  = fuel vapour, heat, oxygen, soot      (heat 1.0 is about 1500 K)
//   wood = surface heat, gas left to give off, ember glow, 1 where there is wood
// Hot wood gives off gas. Gas burns only where it is hot AND has oxygen; anything
// else drifts off as smoke until a flame catches it. Oxygen only gets in through
// the front opening, pulled by the gas that climbs the flue. An outdoor pit is the
// same fire inside a round wall: open air above the rim on every side, and wind.
#ifdef MEASURE
layout(local_size_x = 64) in;
#else
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#endif
layout(push_constant, std430) uniform Params { vec4 origin; ivec4 size; vec4 a; vec4 b; vec4 c; } p;
// origin.w = cell size, size.w = event count, a = time, dt, draft, heartiness, b = log count, height of a fire pit's rim (0 = fireplace), wind x, wind z,
// c = height of the grate (no flame below it), how high the flames reach, how far from the middle a pit burns well
#define DX p.origin.w
#define TIME p.a.x
#define DT p.a.y
const ivec3 SIDE[6] = ivec3[6](ivec3(1,0,0), ivec3(-1,0,0), ivec3(0,1,0), ivec3(0,-1,0), ivec3(0,0,1), ivec3(0,0,-1));

float hash(vec3 q) { q = fract(q * 0.3183099 + 0.1); q *= 17.0; return fract(q.x * q.y * q.z * (q.x + q.y + q.z)); }
float noise(vec3 q) {
	vec3 i = floor(q), f = fract(q); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
bool outside(ivec3 c) { return any(lessThan(c, ivec3(0))) || any(greaterThanEqual(c, p.size.xyz)); }
#define RIM p.b.y
bool open_air(ivec3 c);
vec3 place(ivec3 c) { return p.origin.xyz + (vec3(c) + 0.5) * DX; }

// Beyond the front and the top of a fireplace, and beyond every side of a pit above its rim, there is only air.
bool open_air(ivec3 c) {
	if (RIM > 0.0) return outside(c) && c.y >= 0 && place(c).y > RIM;
	return c.x < 0 || c.y >= p.size.y;
}
// How far out from the heart of a pit this is, 1 where it stops burning well. The heart leans with the
// wind, and now and then a stretch of the edge catches and behaves as if it were nearer the middle.
vec2 lean(vec3 q) { return q.xz - p.b.zw * 0.30 * max(q.y - RIM, 0.0); }
float brush(vec3 q) { return smoothstep(0.58, 0.72, noise(vec3(normalize(lean(q) + 1e-4) * 1.6, TIME * 0.6) + 7.0)); }
float ring(vec3 q) {
	return length(lean(q)) / p.c.z * (1.0 - 0.66 * brush(q));
}
float heart(vec3 q) { float r = ring(q); return RIM > 0.0 ? exp(-r * r * 2.3) : 1.0; }
#ifndef VOXELIZE
layout(set = 0, binding = 0) uniform sampler3D mask;    // 0 air, 0.25 masonry, 0.5 coals, 1 wood | patchiness | seam between logs
// Past the front and the top is open air; every other side is masonry.
float kind(ivec3 c) {
	if (RIM > 0.0) return open_air(c) ? 0.0 : outside(c) ? 0.25 : texelFetch(mask, c, 0).r;
	if (c.x < 0) return texelFetch(mask, ivec3(0, clamp(c.yz, ivec2(0), p.size.yz - 1)), 0).r;
	if (c.y >= p.size.y) return 0.0;
	return outside(c) ? 0.25 : texelFetch(mask, c, 0).r;
}
bool solid(ivec3 c) { return kind(c) > 0.1; }
float gives_off(vec4 w, float k, float patchy) {
	return k > 0.75 ? w.g * smoothstep(0.20, 0.52, w.r) * (0.06 + 1.5 * patchy * patchy) : 0.05 * w.r * patchy * patchy;
}
#endif

#ifdef VOXELIZE
layout(set = 0, binding = 1, rgba16f) uniform restrict writeonly image3D result;
struct Log { vec4 a; vec4 b; };
layout(set = 0, binding = 2, std430) restrict readonly buffer Logs { Log list[16]; } logs;
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID); if (outside(c)) return;
	vec3 q = place(c);
	float k = 0.0;
	if (RIM > 0.0) {
		float ring = length(q.xz);
		if (q.y < 0.255 + 0.085 * smoothstep(1.0, 0.15, ring / 0.44) + 0.025 * noise(q * 14.0)) k = 0.5;
		if (q.y < RIM && ring > 0.47) k = 0.25;
	} else {
	// The smoke chamber narrows over the opening
	if (q.y > 1.34 && q.x < 0.34) k = 0.25;
	if (q.x > 1.18 - max(q.y - 0.9, 0.0) * 0.55) k = 0.25;
	vec2 m = (q.xz - vec2(0.55, 0.0)) / vec2(0.50, 0.76);
	if (q.y < 0.06 + 0.055 * smoothstep(1.05, 0.25, length(m)) + 0.02 * noise(q * 14.0)) k = 0.5;
	}
	float first = 9.0, second = 9.0;
	for (int i = 0; i < int(p.b.x); i++) {
		vec3 a = logs.list[i].a.xyz, d = logs.list[i].b.xyz - a;
		float t = dot(q - a, d) / dot(d, d), s = clamp(t, 0.0, 1.0);
		float r = length(q - a - d * s) - mix(logs.list[i].a.w, logs.list[i].b.w, s);
		if (r < first) { second = first; first = r; } else second = min(second, r);
	}
	if (first < 0.25 * DX) k = 1.0;
	imageStore(result, c, vec4(k, smoothstep(0.30, 0.78, noise(q * 11.0)), smoothstep(0.09, 0.02, second), 1.0));
}
#endif

#ifdef ADVECT
layout(set = 0, binding = 1) uniform sampler3D velocity;
layout(set = 0, binding = 2) uniform sampler3D gas;
layout(set = 0, binding = 3, rgba16f) uniform restrict writeonly image3D velocity_out;
layout(set = 0, binding = 4, rgba16f) uniform restrict writeonly image3D gas_out;
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID); if (outside(c)) return;
	if (solid(c)) {
		// Walls copy the gas beside them, so sampling near a wall is not diluted.
		vec4 sum = vec4(0.0); float n = 0.0;
		for (int i = 0; i < 6; i++) { ivec3 q = c + SIDE[i]; if (!outside(q) && !solid(q)) { sum += texelFetch(gas, q, 0); n += 1.0; } }
		imageStore(velocity_out, c, vec4(0.0)); imageStore(gas_out, c, n > 0.0 ? sum / n : vec4(0.0)); return;
	}
	vec3 at = vec3(c) + 0.5, size = vec3(p.size.xyz); float k = DT / DX;
	vec3 mid = at - 0.5 * k * texelFetch(velocity, c, 0).xyz;
	vec3 from = at - k * textureLod(velocity, mid / size, 0.0).xyz;
	vec4 g = textureLod(gas, from / size, 0.0);
	if (RIM > 0.0) {
		vec3 e = min(from, size - from); float side = min(min(e.x, e.z), size.y - from.y);
		if (side < 0.5) g = mix(vec4(0.0, 0.0, 1.0, 0.0), g, clamp(side + 0.5, 0.0, 1.0));
	} else if (from.x < 0.5) g = mix(vec4(0.0, 0.0, 1.0, 0.0), g, clamp(from.x + 0.5, 0.0, 1.0));   // fresh air from the room
	imageStore(velocity_out, c, vec4(textureLod(velocity, from / size, 0.0).xyz, 0.0));
	imageStore(gas_out, c, g);
}
#endif

#ifdef CURL
layout(set = 0, binding = 1) uniform sampler3D velocity;
layout(set = 0, binding = 2, rgba16f) uniform restrict writeonly image3D curl_out;
vec3 v(ivec3 c) { return texelFetch(velocity, clamp(c, ivec3(0), p.size.xyz - 1), 0).xyz; }
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID); if (outside(c)) return;
	vec3 x = v(c + SIDE[0]) - v(c + SIDE[1]), y = v(c + SIDE[2]) - v(c + SIDE[3]), z = v(c + SIDE[4]) - v(c + SIDE[5]);
	vec3 w = vec3(y.z - z.y, z.x - x.z, x.y - y.x) * 0.5 / DX;
	imageStore(curl_out, c, vec4(w, length(w)));
}
#endif

#ifdef REACT
layout(set = 0, binding = 1) uniform sampler3D velocity_old;
layout(set = 0, binding = 2) uniform sampler3D velocity;
layout(set = 0, binding = 3) uniform sampler3D gas_old;
layout(set = 0, binding = 4) uniform sampler3D gas_hat;
layout(set = 0, binding = 5) uniform sampler3D wood;
layout(set = 0, binding = 6) uniform sampler3D curl;
layout(set = 0, binding = 7, rgba16f) uniform restrict writeonly image3D velocity_out;
layout(set = 0, binding = 8, rgba16f) uniform restrict writeonly image3D gas_out;
struct Event { vec4 at; vec4 way; vec4 more; };         // place, radius | direction, kind (1 burst, 2 whirl) | gas, heat, 0, 0
layout(set = 0, binding = 9, std430) restrict readonly buffer Events { Event list[32]; } events;
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID); if (outside(c)) return;
	if (solid(c)) { imageStore(velocity_out, c, vec4(0.0)); imageStore(gas_out, c, texelFetch(gas_hat, c, 0)); return; }
	vec3 size = vec3(p.size.xyz), at = vec3(c) + 0.5, q = place(c); float k = DT / DX;
	// MacCormack correction keeps the flames crisp instead of blurring them a little every step.
	vec3 back = k * textureLod(velocity_old, (at - 0.5 * k * texelFetch(velocity_old, c, 0).xyz) / size, 0.0).xyz;
	vec4 hat = texelFetch(gas_hat, c, 0), g = hat + 0.5 * (texelFetch(gas_old, c, 0) - textureLod(gas_hat, (at + back) / size, 0.0));
	ivec3 base = ivec3(floor(at - back - 0.5)); vec4 lo = hat, hi = hat;
	for (int i = 0; i < 8; i++) { vec4 s = texelFetch(gas_old, clamp(base + ivec3(i & 1, (i >> 1) & 1, i >> 2), ivec3(0), p.size.xyz - 1), 0); lo = min(lo, s); hi = max(hi, s); }
	g = clamp(g, lo, hi);
	vec3 v = texelFetch(velocity, c, 0).xyz;

	// Wood and coals beside this cell: gas out, heat across
	float warm = 0.0, touching = 0.0;
	for (int i = 0; i < 6; i++) {
		ivec3 o = c + SIDE[i]; float w = outside(o) ? 0.0 : kind(o);
		if (w < 0.4) continue;
		vec4 s = texelFetch(wood, o, 0); float patchy = texelFetch(mask, o, 0).g;
		float out_gas = gives_off(s, w, patchy) * heart(q) * (RIM > 0.0 && w < 0.75 ? 60.0 : 1.0) * p.a.w * DT * 0.025 / DX;
		g.r += out_gas * 4.6;
		v -= vec3(SIDE[i]) * out_gas * 5.0;
		warm += s.r; touching += 1.0;
	}
	if (touching > 0.0) { float w = warm / touching; g.g += max(w * 0.80 - g.g, 0.0) * min(DT * 5.0 * touching * 0.025 / DX, 0.6); }

	for (int i = 0; i < p.size.w; i++) {
		vec4 a = events.list[i].at, d = events.list[i].way, e = events.list[i].more;
		vec3 r = q - a.xyz; float f = exp(-dot(r, r) / (a.w * a.w));
		if (f < 0.02) continue;
		if (d.w < 1.5) { v += d.xyz * f; g.r += e.x * f; g.g += e.y * f; }
		else {
			// Air spiralling into a gap between two logs, drawn along it
			float s = length(d.xyz); vec3 axis = d.xyz / s;
			v += (cross(axis, r / a.w) * 1.6 + axis * 0.5 - (r - axis * dot(r, axis)) / a.w * 0.8) * s * f * DT;
			g.b = min(g.b + e.x * f * DT, 1.0);
			g.r += e.y * f * DT;
		}
	}

	if (RIM > 0.0) { float core = heart(q); g.b = mix(g.b, 1.0, min(DT * 5.0 * core * core * smoothstep(0.95, 0.40, q.y), 1.0)); }

	// Burn: needs heat to start and oxygen to go on
	float lit = smoothstep(0.17, 0.34, g.g);
	float burn = min(g.r, g.b * 1.5) * lit * (1.0 - exp(-DT * 11.0));
	float rich = clamp(g.r - g.b * 0.8, 0.0, 1.0);
	g.r -= burn;
	g.b = max(g.b - burn * 0.62, 0.0);
	g.g += burn * 2.7;
	g.a += burn * (0.03 + 0.7 * rich);
	// Soot radiates its heat away, hottest first, and burns up where there is air
	g.g -= DT * (5.0 * g.g * g.g * g.g * g.g + 2.1 * g.g);
	g.a *= exp(-DT * (0.30 + 5.0 * lit * g.b));
	g.r *= exp(-DT * 0.35);
	// Cold air mixes in at the top and round the edge, so flames thin out there instead of ending in a line
	float reach = p.c.y + 0.42 * (noise(vec3(q.xz * 5.0, TIME * 0.9)) - 0.5);
	if (RIM > 0.0) reach = mix(RIM - 0.10, reach, heart(q));
	float thin = smoothstep(-0.12, 0.30, q.y - reach);
	g.g *= exp(-DT * 9.0 * thin); g.r *= exp(-DT * 7.0 * thin); g.a *= exp(-DT * 2.0 * thin);
	// Under the grate only spent charcoal is left: it glows, but has no gas to make a flame
	float under = smoothstep(0.02, -0.02, q.y - p.c.x);
	g.r *= 1.0 - under; g.a *= 1.0 - under;
	g = clamp(g, vec4(0.0), vec4(3.0, 1.6, 1.0, 3.0));

	// Hot gas rises; eddies too small for the grid are given back
	v.y += DT * (13.0 * g.g - 0.6 * (g.a + g.r));
	vec4 w = texelFetch(curl, c, 0); vec3 grad = vec3(0.0);
	for (int i = 0; i < 6; i++) grad += vec3(SIDE[i]) * texelFetch(curl, clamp(c + SIDE[i], ivec3(0), p.size.xyz - 1), 0).w;
	v += cross(grad / (length(grad) + 0.01), w.xyz) * DX * DT * 9.0;
	vec3 n = q * 9.0 - vec3(0.0, TIME * 2.2, 0.0);
	v += (vec3(noise(n), noise(n + 31.7), noise(n + 63.1)) - 0.5) * vec3(1.0, 0.5, 1.0) * DT * (2.0 + 16.0 * min(g.g, 0.8));
	if (RIM > 0.0) {
		// The rising core draws the rest in towards it, and air seeps up through the coals under it
		float low = smoothstep(1.0, 0.45, q.y);
		v.xz -= q.xz * DT * 34.0 * low * (1.0 - brush(q)) * smoothstep(0.02, 0.12, length(q.xz));
		// Wind blows in from the edges and leans on everything above the wall
		if (q.y > RIM) { ivec2 e = min(c.xz, p.size.xz - 1 - c.xz); v.xz = mix(v.xz, p.b.zw, min(e.x, e.y) < 2 ? 0.20 : DT * 0.9); }
	} else if (c.y > p.size.y - 4) v.y = max(v.y, 0.9 * p.a.z);
	v *= 1.0 - DT * 0.5;
	imageStore(velocity_out, c, vec4(clamp(v, vec3(-7.0), vec3(7.0)), burn / DT));
	imageStore(gas_out, c, g);
}
#endif

#ifdef WOOD
layout(set = 0, binding = 1) uniform sampler3D wood;
layout(set = 0, binding = 2) uniform sampler3D gas;
layout(set = 0, binding = 3) uniform sampler3D velocity;
layout(set = 0, binding = 4, rgba16f) uniform restrict writeonly image3D wood_out;
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID); if (outside(c)) return;
	float k = kind(c);
	if (k < 0.4) { imageStore(wood_out, c, vec4(0.0)); return; }
	vec4 w = texelFetch(wood, c, 0); vec4 m = texelFetch(mask, c, 0);
	if (w.a < 0.5) w = vec4(k > 0.75 ? 0.45 + 0.25 * m.g : 0.75, 0.6, 0.3, 1.0);
	float near = 0.0, n = 0.0, air = 0.0, heat = 0.0, oxygen = 0.0, speed = 0.0;
	for (int i = 0; i < 6; i++) {
		ivec3 o = c + SIDE[i]; if (outside(o)) continue;
		float q = kind(o);
		if (q > 0.4) { near += texelFetch(wood, o, 0).r; n += 1.0; }
		else if (q < 0.1) { vec4 g = texelFetch(gas, o, 0); heat += g.g; oxygen += g.b; speed += length(texelFetch(velocity, o, 0).xyz); air += 1.0; }
	}
	float h = w.r, given = gives_off(w, k, m.g), embers = 0.0;
	if (n > 0.0) h += DT * 2.2 * (near / n - w.r);
	if (air > 0.0) {
		heat /= air; oxygen /= air; speed /= air;
		h += DT * (heat > h ? 1.9 : 0.55) * (heat - h);
		// Charcoal burns on its surface: more air, more glow
		embers = oxygen * (0.30 + 0.9 * speed) * smoothstep(0.24, 0.50, h);
		h += DT * 1.5 * embers * (1.05 - h);
	}
	h -= DT * (0.55 * h * h * h * h + 0.40 * given);
	if (k < 0.75) h = max(h, (0.52 + 0.2 * m.g) * mix(0.55, 1.0, heart(place(c))));
	else h = max(h, 0.10 + 0.22 * m.b);
	// Gas works its way out from deeper in the wood, faster in some places than others
	float supply = 0.012 + 0.42 * smoothstep(0.46, 0.74, noise(place(c) * 6.0 + vec3(TIME * 0.06, TIME * 0.13, TIME * 0.09)));
	w.g = clamp(w.g + DT * (supply * (1.0 - w.g) - 0.42 * given), 0.0, 1.0);
	w.b = mix(w.b, clamp(embers, 0.0, 1.5), 1.0 - exp(-DT * 3.0));
	imageStore(wood_out, c, vec4(clamp(h, 0.0, 1.3), w.g, w.b, 1.0));
}
#endif

#ifdef DIVERGENCE
layout(set = 0, binding = 1) uniform sampler3D velocity;
layout(set = 0, binding = 2, r32f) uniform restrict writeonly image3D result;
// Flow out of this cell through one side
float leaves(ivec3 c, ivec3 way, vec3 own) {
	ivec3 o = c + way;
	if (open_air(o)) return dot(own, vec3(way));
	return solid(o) ? 0.0 : dot(texelFetch(velocity, o, 0).xyz, vec3(way));
}
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID); if (outside(c)) return;
	if (solid(c)) { imageStore(result, c, vec4(0.0)); return; }
	vec4 own = texelFetch(velocity, c, 0);
	float d = 0.0;
	for (int i = 0; i < 6; i++) d += leaves(c, SIDE[i], own.xyz);
	// Burning gas swells: that is the push behind a flare-up
	imageStore(result, c, vec4(0.5 * d - own.w * DX * 0.55));
}
#endif

#ifdef PRESSURE
layout(set = 0, binding = 1) uniform sampler3D pressure;
layout(set = 0, binding = 2) uniform sampler3D divergence;
layout(set = 0, binding = 3, r32f) uniform restrict writeonly image3D result;
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID); if (outside(c)) return;
	float own = texelFetch(pressure, c, 0).r, sum = 0.0;
	if (solid(c)) { imageStore(result, c, vec4(0.0)); return; }
	for (int i = 0; i < 6; i++) {
		ivec3 o = c + SIDE[i];
		if (open_air(o)) continue;     // open air: pressure 0
		sum += solid(o) ? own : texelFetch(pressure, o, 0).r;
	}
	imageStore(result, c, vec4((sum - texelFetch(divergence, c, 0).r) / 6.0));
}
#endif

#ifdef PROJECT
layout(set = 0, binding = 1) uniform sampler3D pressure;
layout(set = 0, binding = 2) uniform sampler3D velocity;
layout(set = 0, binding = 3, rgba16f) uniform restrict writeonly image3D result;
float f(ivec3 c, float own) { if (open_air(c)) return 0.0; return solid(c) ? own : texelFetch(pressure, c, 0).r; }
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID); if (outside(c)) return;
	if (solid(c)) { imageStore(result, c, vec4(0.0)); return; }
	vec4 v = texelFetch(velocity, c, 0); float own = texelFetch(pressure, c, 0).r;
	vec3 push = vec3(0.0), lo = vec3(-9.0), hi = vec3(9.0);
	for (int i = 0; i < 6; i++) {
		vec3 way = vec3(SIDE[i]);
		push += way * f(c + SIDE[i], own);
		if (solid(c + SIDE[i])) { hi = mix(hi, vec3(0.0), max(way, 0.0)); lo = mix(lo, vec3(0.0), max(-way, 0.0)); }
	}
	v.xyz = clamp(v.xyz - 0.5 * push, lo, hi);
	imageStore(result, c, v);
}
#endif

#ifdef LIGHT
layout(set = 0, binding = 1) uniform sampler3D light;
layout(set = 0, binding = 2) uniform sampler3D gas;
layout(set = 0, binding = 3) uniform sampler3D wood;
layout(set = 0, binding = 4, rgba16f) uniform restrict writeonly image3D result;
// Firelight spreading from cell to cell, so it reaches bricks, bark and smoke.
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID); if (outside(c)) return;
	float sum = 0.0;
	for (int i = 0; i < 6; i++) { ivec3 o = c + SIDE[i]; if (!outside(o)) sum += texelFetch(light, o, 0).r; }
	vec4 g = texelFetch(gas, c, 0), w = texelFetch(wood, c, 0);
	float h = min(g.g, 1.1), made = solid(c) ? 0.25 * w.r * w.r * w.b : h * h * h * smoothstep(0.02, 0.2, g.a + g.r * 0.4);
	float keep = solid(c) ? 0.70 : 0.985;
	float spread = DX * 40.0;
	imageStore(result, c, vec4(mix(texelFetch(light, c, 0).r, sum / 6.0 * keep + made * 0.30 * spread, 0.85)));
}
#endif

#ifdef SHOW
layout(set = 0, binding = 1) uniform sampler3D gas;
layout(set = 0, binding = 2) uniform sampler3D velocity;
layout(set = 0, binding = 3) uniform sampler3D light;
layout(set = 0, binding = 4) uniform sampler3D wood;
layout(set = 0, binding = 5, rgba16f) uniform restrict writeonly image3D fire_out;
layout(set = 0, binding = 6, rgba16f) uniform restrict writeonly image3D wood_out;
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID); if (outside(c)) return;
	vec4 g = texelFetch(gas, c, 0);
	// Unburnt gas away from the heat shows as pale smoke; soot as dark
	float smoke = g.a * 0.55 + g.r * smoothstep(0.42, 0.12, g.g) * 0.9;
	imageStore(fire_out, c, vec4(g.g * smoothstep(0.0, 0.10, g.a + g.r + texelFetch(velocity, c, 0).w * 0.1), smoke, texelFetch(velocity, c, 0).w, texelFetch(light, c, 0).r));
	imageStore(wood_out, c, texelFetch(wood, c, 0));
}
#endif

#ifdef MEASURE
layout(set = 0, binding = 1) uniform sampler3D gas;
layout(set = 0, binding = 2) uniform sampler3D wood;
layout(set = 0, binding = 3, std430) restrict readonly buffer Sites { vec4 list[64]; } sites;
layout(set = 0, binding = 4, std430) restrict writeonly buffer Results { vec4 list[64]; } results;
void main() {
	int id = int(gl_GlobalInvocationID.x);
	ivec3 at = clamp(ivec3((sites.list[id].xyz - p.origin.xyz) / DX), ivec3(0), p.size.xyz - 1);
	vec4 w = texelFetch(wood, at, 0);
	int z = id * p.size.z / 64; float heat = 0.0, high = 0.0;
	for (int y = 0; y < p.size.y; y += 2) for (int x = 0; x < p.size.x; x += 2) {
		vec4 g = texelFetch(gas, ivec3(x, y, z), 0); float e = kind(ivec3(x, y, z)) > 0.1 ? 0.0 : pow(min(g.g, 1.2), 4.0);
		heat += e; high += e * (float(y) + 0.5) * DX;
	}
	float cell = 4.0 * DX * DX;
	results.list[id] = vec4(w.r, w.b, heat * cell, high * cell);
}
#endif
