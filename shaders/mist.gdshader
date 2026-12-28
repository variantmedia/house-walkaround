shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Drifting valley mist on large cards, faded where it meets geometry or the camera.
uniform sampler2D noise_tex : filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 color : source_color = vec3(0.36, 0.43, 0.58);
uniform float density = 0.5;
uniform float soft = 14.0;
uniform vec2 near = vec2(8.0, 40.0); // metres from the eye over which it appears
uniform bool turns = false;          // a card that stays upright and faces the view
varying vec3 world;
void vertex() {
	if (turns) {
		vec3 root = MODEL_MATRIX[3].xyz;
		vec3 to = INV_VIEW_MATRIX[3].xyz - root;
		vec3 right = normalize(vec3(to.z, 0.0, -to.x) + vec3(1e-4, 0.0, 0.0));
		VERTEX = inverse(mat3(MODEL_MATRIX)) * (right * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0));
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float n = texture(noise_tex, UV * vec2(1.6, 0.7) + vec2(TIME * 0.0016, world.y * 0.002)).r;
	float n2 = texture(noise_tex, UV * vec2(3.7, 1.9) - vec2(TIME * 0.0023, 0.3)).r;
	float shape = smoothstep(0.0, 0.35, UV.x) * smoothstep(1.0, 0.65, UV.x) * smoothstep(0.0, 0.5, UV.y) * smoothstep(1.0, 0.72, UV.y);
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float gap = clamp((VERTEX.z - v.z / v.w) / soft, 0.0, 1.0);
	ALBEDO = color;
	ALPHA = shape * smoothstep(0.30, 0.85, n * 0.75 + n2 * 0.35) * density * gap * smoothstep(near.x, near.y, -VERTEX.z);
}
