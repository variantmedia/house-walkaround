shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Clear pool water: refraction, depth absorption, Fresnel reflection and ripple rings.
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable;
uniform vec3 absorption = vec3(0.62, 0.115, 0.13);
uniform vec3 scatter : source_color = vec3(0.012, 0.20, 0.21);
uniform float scatter_density = 0.30;
uniform float wave_height = 0.007;
uniform float refraction = 0.035;
uniform float agitation = 0.0;
uniform vec4 fall_point = vec4(7.2, 1.9, 0.0, 0.0);
uniform vec4 slide_point = vec4(12.0, 1.4, 0.0, 0.0);
// x, z, start time, strength of the most recent disturbances
uniform vec4 ripples[6];
global uniform float game_time;
varying vec3 world;

float ring(vec2 p, vec4 r) {
	float age = game_time - r.z;
	if (r.w <= 0.0 || age < 0.0 || age > 4.0) return 0.0;
	float d = distance(p, r.xy);
	float front = age * 1.7;
	return sin((d - front) * 11.0) * exp(-pow((d - front) * 2.0, 2.0)) * exp(-age * 1.1) * r.w;
}
float source_wave(vec2 p, vec2 c, float s) {
	float d = distance(p, c);
	return sin(d * 13.0 - TIME * 8.0) * exp(-d * 0.95) * s;
}
float height(vec2 p) {
	float h = sin(p.x * 2.1 + TIME * 0.9) * 0.5 + sin(p.y * 2.7 - TIME * 1.1 + p.x) * 0.4 + sin((p.x + p.y) * 4.3 + TIME * 1.7) * 0.2;
	h *= wave_height;
	h += source_wave(p, fall_point.xy, 0.016) + source_wave(p, slide_point.xy, 0.013);
	for (int i = 0; i < 6; i++) h += ring(p, ripples[i]) * 0.05;
	return h;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += height(world.xz) * clamp(COLOR.g * 1.6 * 3.0, 0.15, 1.0);
}

void fragment() {
	vec2 p = world.xz;
	const float STEP = 0.05;
	float h = height(p);
	vec2 slope = vec2(height(p + vec2(STEP, 0.0)) - h, height(p + vec2(0.0, STEP)) - h) / STEP;
	vec2 a = texture(normal_tex, p * 0.23 + vec2(TIME * 0.016, TIME * 0.011)).xy * 2.0 - 1.0;
	vec2 b = texture(normal_tex, p * 0.51 - vec2(TIME * 0.021, TIME * -0.017)).xy * 2.0 - 1.0;
	float near_fall = exp(-distance(p, fall_point.xy) * 1.3) + exp(-distance(p, slide_point.xy) * 1.5);
	vec2 fine = (a + b * 0.6) * (0.10 + 0.22 * near_fall);
	vec3 n = normalize(vec3(-slope.x - fine.x, 1.0, -slope.y - fine.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(FRONT_FACING ? n : -n, 0.0)).xyz);
	vec2 offs = n.xz * refraction;
	vec2 suv = SCREEN_UV + vec2(offs.x, -offs.y) * clamp(2.5 / max(-VERTEX.z, 0.5), 0.15, 1.6);
	float z = texture(depth_tex, suv).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(suv * 2.0 - 1.0, z, 1.0);
	vec3 behind = vp.xyz / vp.w;
	if (behind.z > VERTEX.z) {
		suv = SCREEN_UV;
		z = texture(depth_tex, suv).r;
		vp = INV_PROJECTION_MATRIX * vec4(suv * 2.0 - 1.0, z, 1.0);
		behind = vp.xyz / vp.w;
	}
	vec3 bg = textureLod(screen_tex, suv, 0.0).rgb;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float foam = clamp(near_fall * 1.5 - 0.35 + (a.x + b.y) * 0.5, 0.0, 1.0) * smoothstep(0.15, 0.8, near_fall);
	if (FRONT_FACING) {
		float d = min(distance(behind, VERTEX), 14.0);
		vec3 trans = exp(-absorption * d);
		float s = 1.0 - exp(-scatter_density * d);
		float fres = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);
		vec3 body = bg * trans + scatter * s * 0.55;
		ALBEDO = mix(vec3(0.0), vec3(0.75, 0.88, 0.88), foam * 0.7);
		EMISSION = body * (1.0 - fres) * (1.0 - foam * 0.7);
		ROUGHNESS = mix(0.04, 0.6, foam);
	} else {
		// From below: total internal reflection outside Snell's window.
		float window = smoothstep(0.60, 0.72, ndv);
		ALBEDO = vec3(0.0);
		EMISSION = mix(scatter * 0.75 + vec3(0.0, 0.02, 0.02), bg, window);
		ROUGHNESS = 0.15;
	}
	SPECULAR = 0.5;
}
