shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_schlick_ggx;
// A drink that keeps level. The mesh is the whole space inside the cup; everything over the surface is cut away, and
// where that lets the far wall of it be seen from behind, what shows is the top of the drink.
instance uniform vec4 top = vec4(0.0, 1.0, 0.0, 1.0);     // the surface in the cup's own space: which way is up, and how high
uniform float cloudy : hint_range(0.0, 1.0) = 0.0;        // 0: wine or water; 1: cocoa
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	if (dot(top.xyz, at) > top.w) {
		discard;
	}
	vec3 tint = clamp(COLOR.rgb * 1.6, 0.0, 1.0);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = pow(1.0 - ndv, 1.6);
	vec3 thick = pow(max(tint, vec3(0.004)), vec3(1.6));
	if (!FRONT_FACING) {
		vec3 up = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(top.xyz, 0.0)).xyz);
		// Where the line of sight met the surface on its way in
		vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
		vec3 way = eye - at;
		vec3 q = at + way * (top.w - dot(top.xyz, at)) / max(dot(top.xyz, way), 1e-5);
		NORMAL = up;
		edge = 0.0;
		float froth = texture(noise_tex, q.xz * 9.0).r * 0.6 + texture(noise_tex, q.xz * 31.0).r * 0.4;
		thick = mix(thick, tint * (0.85 + 0.9 * smoothstep(0.45, 0.75, froth)), cloudy);
	}
	ALBEDO = mix(mix(thick * 0.42, tint * 0.50, edge), thick, cloudy);
	ROUGHNESS = mix(0.04, 0.32, cloudy);
	SPECULAR = 0.4;
	BACKLIGHT = thick * 0.25 * (1.0 - cloudy);
	EMISSION = thick * (0.25 + edge) * 0.055 * (1.0 - cloudy);
}
