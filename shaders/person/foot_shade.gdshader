shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;
// The soft patch of shade under a foot, in the Simple version of her. scripts/person/foot_shade.gd lays it on the ground.
instance uniform float dark = 0.0;

void vertex() {
	// A little nearer than the ground, so that uneven stones don't cut into it.
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at *= 1.0 - 0.012 / max(length(at), 0.1);
	POSITION = PROJECTION_MATRIX * vec4(at, 1.0);
}

void fragment() {
	float out_ = length(UV * 2.0 - 1.0);
	float soft = 1.0 - smoothstep(0.15, 1.0, out_);
	ALBEDO = vec3(0.0);
	ALPHA = soft * dark;
}
