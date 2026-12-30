shader_type spatial;
render_mode blend_mul, unshaded, depth_draw_never, shadows_disabled, fog_disabled;
// Where a boot has pressed into something soft: the pile of a rug, fallen leaves, grass. It only makes what is there
// darker or lighter, so it suits any light: dark along the side that is pressed deepest, light on the lip pushed up
// round it. INSTANCE_CUSTOM: when it was made, how deep, how long it lasts, a number of its own. COLOR.r: how soft the
// edge is, from soil to pile. COLOR.a: which foot.
#include "res://shaders/person/noise.gdshaderinc"
#include "res://shaders/person/sole.gdshaderinc"
global uniform float game_time;
varying flat vec4 mark;
varying flat vec4 kind;

void vertex() {
	mark = INSTANCE_CUSTOM;
	kind = COLOR;
	float age = (game_time - mark.x) / max(mark.z, 0.01);
	// A hair nearer the eye than the ground it lies on.
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v *= 1.0 - 0.012 / max(length(v), 0.05);
	POSITION = age >= 1.0 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * vec4(v, 1.0);
}

void fragment() {
	float age = clamp((game_time - mark.x) / max(mark.z, 0.01), 0.0, 1.0);
	vec2 seed = vec2(mark.w * 57.0, mark.w * 131.0);
	vec2 p = vec2((UV.x - 0.5) * 0.17 * kind.a, (UV.y - 0.5) * 0.31);
	float n = mottle(p * 70.0 + seed) - 0.5;
	float in_ = sole(p) + n * mix(0.008, 0.004, kind.r);
	// The edge is steep at first and slumps as it comes back up.
	float edge = mix(0.004, 0.012, kind.r) * (1.0 + age * 1.6);
	float pressed = smoothstep(-edge * 0.3, edge, in_);
	// Her weight is on the heel and the ball, and less on the shank between.
	float weight = 1.0 - 0.45 * smoothstep(-0.055, -0.035, p.y) * smoothstep(0.005, -0.015, p.y);
	float lip = smoothstep(-edge * 2.2, -edge * 0.6, in_) * (1.0 - smoothstep(-edge * 0.6, edge * 0.2, in_));
	// Darkest just inside the edge, where the side of it is.
	float side = pressed * (1.0 - smoothstep(edge, edge + 0.012, in_));
	float left = (1.0 - age) * (1.0 - age) * mark.y;
	float by = -left * (0.34 * pressed * weight + 0.22 * side) + left * 0.10 * lip;
	ALBEDO = vec3(1.0 + by);
}
