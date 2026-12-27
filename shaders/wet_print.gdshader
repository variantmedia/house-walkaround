shader_type spatial;
render_mode depth_draw_never, shadows_disabled, diffuse_burley;
// A wet boot print, or a small pool of drips: the floor darker and glossy, drying from the edges in and in patches.
// INSTANCE_CUSTOM: when it was made, how wet, how long it lasts, a number of its own.
// COLOR: nothing under the toe, nothing under the heel, 1 for a pool, which foot.
#include "res://shaders/person/noise.gdshaderinc"
global uniform float game_time;       // not TIME, which would make lamps redraw their shadows
varying flat vec4 mark;
varying flat vec4 kind;

void vertex() {
	mark = INSTANCE_CUSTOM;
	kind = COLOR;
	float age = (game_time - mark.x) / max(mark.z, 0.01);
	// A hair nearer the eye than the floor it lies on.
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v *= 1.0 - 0.014 / max(length(v), 0.05);
	POSITION = age >= 1.0 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * vec4(v, 1.0);
}

// Metres inside the outline of a sole, toe toward +y. Below 0 outside it.
float sole(vec2 p) {
	// Boots turn in a little toward the toe.
	p.x -= 0.010 * smoothstep(0.0, 0.10, p.y);
	float half_ = mix(0.036, 0.050, smoothstep(-0.045, 0.060, p.y));
	half_ = mix(half_, 0.030, smoothstep(-0.105, 0.0, p.y) * smoothstep(0.045, 0.0, p.y) * 0.55);
	vec2 a = vec2(p.x, p.y - clamp(p.y, -0.083, 0.070));
	return half_ - length(a);
}

void fragment() {
	float age = (game_time - mark.x) / max(mark.z, 0.01);
	vec2 seed = vec2(mark.w * 57.0, mark.w * 131.0);
	float wet;
	if (kind.b > 0.5) {
		vec2 p = (UV - 0.5) * 2.0;
		float n = mottle(p * 3.1 + seed) * 0.6 + mottle(p * 8.0 + seed) * 0.4;
		wet = smoothstep(0.0, 0.10, 0.93 - length(p) - n * 0.55 - age * 0.9);
	} else {
		vec2 p = vec2((UV.x - 0.5) * 0.15 * kind.a, (UV.y - 0.5) * 0.29);
		float n = mottle(p * 90.0 + seed) * 0.55 + mottle(p * 260.0 + seed) * 0.45;
		float in_ = sole(p) + (n - 0.5) * 0.007;
		// The raised shank between heel and ball never touches, and the tread leaves dry lines.
		float shank = smoothstep(-0.046, -0.040, p.y) * smoothstep(-0.002, -0.008, p.y);
		float tread = p.y > -0.004 ? abs(fract((p.y + abs(p.x) * 0.45) * 62.0) - 0.5) : abs(fract(p.y * 62.0) - 0.5);
		float press = smoothstep(0.0, 0.004, in_ - age * 0.045) * (1.0 - shank) * mix(1.0, smoothstep(0.05, 0.17, tread), 0.62);
		// A sole that has lost most of its water only marks where it pressed hardest.
		wet = press * smoothstep(0.0, 0.25, mark.y * 1.25 + 0.05 - n * 0.75 * (1.0 - mark.y));
		wet *= 1.0 - kind.r * smoothstep(0.020, 0.040, p.y);
		wet *= 1.0 - kind.g * smoothstep(-0.030, -0.050, p.y);
		wet *= smoothstep(0.0, 0.3, 1.25 - age * 1.0 - n * 0.55 * age - age * age * 0.30);
	}
	// First the shine goes, then the dark.
	float shine = wet * (1.0 - smoothstep(0.25, 0.75, age));
	ALBEDO = vec3(0.012, 0.009, 0.007);
	ROUGHNESS = mix(0.55, 0.10, shine);
	SPECULAR = 0.5 * shine + 0.05;
	ALPHA = wet * mix(0.46, 0.72, mark.y) * (1.0 - smoothstep(0.55, 1.0, age));
}
