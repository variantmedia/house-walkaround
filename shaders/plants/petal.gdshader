shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// One loose petal or leaf: a cupped oval cut from a small grid.
varying vec2 v_at;

void vertex() {
	v_at = UV * 2.0 - 1.0;
	// Pointed at both ends, cupped along its length.
	VERTEX = vec3(v_at.x * (1.0 - v_at.y * v_at.y * 0.85) * 0.62, 0.30 * dot(v_at, v_at) * 0.5, v_at.y);
	NORMAL = normalize(vec3(-v_at.x * 0.45, 1.0, -v_at.y * 0.45));
}

void fragment() {
	ALBEDO = COLOR.rgb * (0.80 + 0.20 * v_at.y) * (1.0 - 0.25 * smoothstep(0.10, 0.0, abs(v_at.x)));
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.7;
	SPECULAR = 0.25;
	BACKLIGHT = ALBEDO * 0.45;
}
