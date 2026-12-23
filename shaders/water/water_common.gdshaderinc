// Shared by the pool, tub, waterfall and slide shaders.
global uniform float water_quality;   // 0 phone, 1 performance, 2 balanced, 3 high

float hash_dither(vec2 pixel) {
	return fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
}

vec3 view_at(sampler2D depth, mat4 inv_projection, vec2 uv) {
	vec4 v = inv_projection * vec4(uv * 2.0 - 1.0, textureLod(depth, uv, 0.0).r, 1.0);
	return v.xyz / v.w;
}

// Light that a small lamp scatters into a stretch of water: the exact integral of 1/r^2 along the view ray.
float lamp_haze(vec3 from, vec3 dir, float reach, vec3 lamp) {
	vec3 q = from - lamp;
	float b = dot(q, dir);
	float s = inversesqrt(max(dot(q, q) - b * b, 0.004));
	return s * (atan((reach + b) * s) - atan(b * s));
}

// Reflections found on screen. rgb = colour, a = how much to trust it.
vec4 trace_reflection(sampler2D screen, sampler2D depth, mat4 projection, mat4 inv_projection, vec3 from, vec3 dir, float dither, float reach) {
	int steps = water_quality > 2.5 ? 40 : (water_quality > 1.5 ? 24 : (water_quality > 0.5 ? 12 : 0));
	if (steps == 0) return vec4(0.0);
	float before = 0.02;
	for (int i = 0; i < steps; i++) {
		float k = (float(i) + 0.4 + dither * 0.9) / float(steps);
		float t = reach * k * k + 0.03;
		vec3 p = from + dir * t;
		if (p.z > -0.05) break;
		vec4 clip = projection * vec4(p, 1.0);
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) break;
		float gap = view_at(depth, inv_projection, uv).z - p.z;
		if (gap > 0.0 && gap < 0.35 + (t - before) * 1.6) {
			float low = before, high = t;
			for (int j = 0; j < 5; j++) {
				float mid = (low + high) * 0.5;
				p = from + dir * mid;
				clip = projection * vec4(p, 1.0);
				uv = clip.xy / clip.w * 0.5 + 0.5;
				if (view_at(depth, inv_projection, uv).z > p.z) high = mid; else low = mid;
			}
			vec2 edge = smoothstep(vec2(0.0), vec2(0.10), uv) * smoothstep(vec2(1.0), vec2(0.90), uv);
			return vec4(min(textureLod(screen, uv, 0.0).rgb, vec3(6.0)), edge.x * edge.y * (1.0 - k * k * 0.5));
		}
		before = t;
	}
	return vec4(0.0);
}
