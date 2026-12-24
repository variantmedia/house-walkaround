shader_type spatial;
render_mode unshaded, shadows_disabled;
global uniform float game_time;       // the built-in TIME would make every lamp nearby redraw its shadows each frame
// Candle flames everywhere, from the mantel to the garden lanterns. Each leans and flickers to its own
// time, taken from where it stands, and is blue at the wick, amber at the edge and pale in the middle.
uniform float energy = 5.2;
varying float up;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float own = dot(at, vec3(2.3, 0.0, 3.7));
	float t = game_time + own * 3.1;
	float gust = 0.5 + 0.5 * sin(t * 0.7) * sin(t * 0.43 + 1.0);
	up = clamp(UV.y / 0.045, 0.0, 1.0);
	vec2 lean = vec2(sin(t * 2.3) + 0.4 * sin(t * 7.1), cos(t * 1.9) + 0.4 * sin(t * 8.3)) * (0.0009 + 0.0016 * gust);
	VERTEX.xz += lean * up * up * 1.6;
	VERTEX.y += up * up * 0.0035 * (sin(t * 5.7) * sin(t * 3.1));
}

void fragment() {
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	vec3 edge = vec3(1.0, 0.36, 0.07);
	vec3 heart = vec3(1.0, 0.74, 0.36);
	vec3 c = mix(edge, heart, face * face * smoothstep(0.05, 0.45, up));
	c = mix(vec3(0.10, 0.16, 0.55), c, smoothstep(0.0, 0.26, up));
	ALBEDO = c * energy * mix(0.45, 1.0, smoothstep(0.0, 0.35, up)) * mix(0.55, 1.15, face);
}
