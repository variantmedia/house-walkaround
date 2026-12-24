shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
global uniform float game_time;       // the built-in TIME would make every lamp nearby redraw its shadows each frame
// A thread of steam over something hot: one small card that turns to face you, with rising noise in it.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 color = vec3(1.05, 0.72, 0.46);
uniform float density = 0.85;
varying float own;

void vertex() {
	vec3 base = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	own = fract(base.x * 3.7 + base.z * 5.3);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - base));
	vec3 at = base + side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(at, 1.0));
}

void fragment() {
	float up = clamp(1.0 - UV.y, 0.0, 1.0);
	float t = game_time;
	// The thread wanders more the higher it gets, and frays as it cools.
	float bend = (texture(noise_tex, vec2(own, up * 0.22 - t * 0.055)).r - 0.5) * 0.9 * up + 0.10 * sin(t * 0.8 + up * 5.0 + own * 6.0) * up;
	float x = (UV.x - 0.5) * 2.0 - bend;
	float width = mix(0.13, 0.55, up);
	float body = exp(-x * x / (width * width));
	float curl = texture(noise_tex, vec2(x * 0.16 + own, up * 0.35 - t * 0.12)).r * 0.65 + texture(noise_tex, vec2(x * 0.42 - own, up * 0.8 - t * 0.21)).r * 0.35;
	float a = body * smoothstep(0.30, 0.62, curl) * smoothstep(0.0, 0.10, up) * pow(max(1.0 - up, 0.0001), 1.3);
	a *= smoothstep(1.0, 0.7, abs(UV.x - 0.5) * 2.0);
	ALBEDO = color;
	ALPHA = clamp(a * density, 0.0, 1.0);
}
