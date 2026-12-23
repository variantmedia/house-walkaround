shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
// Petals and grass blades: solid geometry, so no alpha test. Vertex colour (scaled by 1/1.6 on export): r = sway, g = ambient
// occlusion, b = random. Per-instance custom data x = tint, y = brightness.


uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float brightness = 1.0;


uniform float translucency = 0.35;
uniform float sway_amount = 0.05;
uniform float sway_speed = 1.0;
global uniform float wind_strength;
varying vec3 v_tint;
varying float v_ao;
uniform bool petal = false;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = dot(origin.xz, vec2(0.21, 0.17));
	float gust = 0.55 + 0.45 * sin(TIME * 0.33 + phase * 0.6);
	float s = sin(TIME * 1.1 * sway_speed + phase + world.y * 0.35) + 0.45 * sin(TIME * 2.7 * sway_speed + dot(world, vec3(1.7, 0.9, 1.3)));
	float amount = (petal ? 0.5 : COLOR.r * 1.6) * sway_amount * wind_strength * gust * s;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * vec3(amount, -abs(amount) * 0.25, amount * 0.6));
	v_ao = petal ? 1.0 : clamp(COLOR.g * 1.6, 0.0, 1.2);
	float r = fract(COLOR.b * 1.6 + INSTANCE_CUSTOM.x);
	v_tint = (petal ? COLOR.rgb * 1.6 * mix(tint, tint_b, INSTANCE_CUSTOM.x) : mix(tint, tint_b, r)) * brightness * mix(0.85, 1.15, fract(r * 7.31));
}

void fragment() {
	ALBEDO = v_tint * mix(0.4, 1.0, min(v_ao, 1.0));
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = petal ? 0.62 : 0.9;
	SPECULAR = petal ? 0.3 : 0.12;
	BACKLIGHT = ALBEDO * translucency;
}
