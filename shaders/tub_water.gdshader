shader_type spatial;
render_mode cull_disabled;
// Hot tub: churning surface with rising bubbles and foam.
uniform sampler2D noise_tex : filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(0.35, 0.78, 0.74);
varying vec3 world;

float churn(vec2 p) {
	float a = texture(noise_tex, p * 0.9 + vec2(TIME * 0.11, TIME * 0.05)).r;
	float b = texture(noise_tex, p * 1.7 - vec2(TIME * 0.09, TIME * 0.13)).r;
	return a * b * 2.4;
}
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (churn(world.xz) - 0.5) * 0.045 * clamp(COLOR.g * 5.0, 0.0, 1.0);
}
void fragment() {
	float c = churn(world.xz);
	vec2 s = vec2(dFdx(c), dFdy(c));
	vec2 n1 = texture(normal_tex, world.xz * 1.3 + TIME * 0.07).xy * 2.0 - 1.0;
	vec3 n = normalize(vec3(n1.x * 0.45, 1.0, n1.y * 0.45));
	NORMAL = normalize((VIEW_MATRIX * vec4(FRONT_FACING ? n : -n, 0.0)).xyz);
	float bubbles = texture(noise_tex, world.xz * 7.0 + vec2(TIME * 0.4, -TIME * 0.31)).r;
	float foam = smoothstep(0.62, 1.15, c + bubbles * 0.45);
	vec3 bg = textureLod(screen_tex, SCREEN_UV + n.xz * 0.03, 1.0).rgb;
	float fres = 0.02 + 0.98 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	ALBEDO = vec3(0.7, 0.85, 0.83) * foam * 0.8;
	EMISSION = bg * tint * (1.0 - fres) * (1.0 - foam * 0.75) + tint * 0.05;
	ROUGHNESS = mix(0.06, 0.7, foam);
}
