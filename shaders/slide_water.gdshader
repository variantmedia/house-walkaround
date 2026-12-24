shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Water racing down the flume. UV.x = metres across, UV.y = seconds of travel, so
// it visibly gathers speed. Vertex colour (x1.6): r = depth, g = towards the
// middle, b = speed / 5 m/s.
#include "res://shaders/water/water_common.gdshaderinc"
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D streak_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D caustic_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 glow_color : source_color = vec3(0.62, 0.95, 0.92);
uniform vec3 water_color : source_color = vec3(0.62, 0.92, 0.94);
varying vec3 tone;

// Roll waves: thin fast water bunches into surges with steep fronts.
float surge(vec2 uv, float lod) {
	vec2 q = vec2(uv.x * 0.55, (uv.y - TIME * 1.12) * 0.34);
	return textureLod(streak_tex, q, lod).b;
}

void vertex() {
	tone = COLOR.rgb * 1.6;
	VERTEX += NORMAL * (surge(UV, 2.0) * 0.030 + (textureLod(noise_tex, vec2(UV.x * 0.7, UV.y - TIME) * 0.8, 1.0).r - 0.5) * 0.012) * smoothstep(0.02, 0.5, tone.r);
}

// Ripples and bubbles are laid out in metres; 3 m/s is the middling speed of the run.
vec2 metres(vec2 uv, float pace) { return vec2(uv.x, (uv.y - TIME * pace) * 3.0); }

void fragment() {
	float deep = clamp(tone.r, 0.0, 1.0);
	float edge = clamp(tone.g, 0.0, 1.0);
	float speed = tone.b * 5.0;
	vec2 m = metres(UV, 1.0), slow = metres(UV, 0.72);
	vec4 rope = texture(streak_tex, vec2(m.x * 0.8, m.y * 0.16));
	float front = texture(streak_tex, vec2(UV.x * 0.55, (UV.y - TIME * 1.12) * 0.34)).b;

	// The wetted edge wanders: tongues of water lick up the wall and slip back.
	float lick = texture(noise_tex, vec2(m.x * 0.35, slow.y * 0.42)).r;
	float reach = edge - 0.30 + deep * 0.55 + (lick - 0.5) * 0.75 + front * 0.18;
	float film = smoothstep(0.0, 0.10, reach);
	float bead = smoothstep(0.0, 0.07, reach) * smoothstep(0.20, 0.09, reach);

	// Chop carried by the flow, and crossing wavelets that lag behind it.
	vec2 a = texture(normal_tex, m * vec2(1.05, 0.62)).xy - 0.5;
	vec2 b = texture(normal_tex, vec2(slow.x * 0.8 + slow.y * 0.55, slow.y * 0.75 - slow.x * 0.6) + 0.4).xy - 0.5;
	vec2 c = texture(normal_tex, vec2(slow.y * 0.55 - slow.x * 0.8, slow.y * 0.75 + slow.x * 0.6)).xy - 0.5;
	vec2 fine = texture(normal_tex, m * vec2(3.1, 1.9) + 0.2).xy - 0.5;
	float next_front = texture(streak_tex, vec2(UV.x * 0.55, (UV.y + 0.03 - TIME * 1.12) * 0.34)).b;
	vec2 tilt = a * 0.85 + (b + c) * 0.62 + fine * 0.40;
	tilt.y += (next_front - front) * 1.5;
	tilt = tilt * (0.45 + 0.55 * deep) * film + vec2(sign(UV.x), 0.0) * bead * 0.35;
	NORMAL = normalize(NORMAL - TANGENT * tilt.x - BINORMAL * tilt.y);

	// Bubbles ride the surge fronts and gather where the water folds over at its edges.
	vec3 lace = texture(foam_tex, m * vec2(1.5, 0.95)).rgb;
	float small = texture(foam_tex, m * vec2(3.6, 2.6)).g;
	float cover = 0.12 + front * 1.15 + (lick - 0.45) * 0.55 * smoothstep(0.75, 0.25, edge) + (rope.r - 0.62) * 0.8 + speed * 0.035;
	cover = clamp(cover, 0.0, 1.0) * film;
	float froth = smoothstep(1.0 - cover, 1.0 - cover * 0.45 + 0.15, lace.r * 0.68 + small * 0.32) * smoothstep(0.05, 0.35, cover);

	vec2 bend = tilt * vec2(0.030, 0.030) * deep * clamp(2.0 / max(-VERTEX.z, 0.5), 0.2, 2.0);
	vec3 bg = textureLod(screen_tex, SCREEN_UV + bend, 0.0).rgb;
	float body = clamp(deep * (0.55 + rope.r * 0.35 + front * 0.6), 0.0, 1.0);
	// Ripples focus the light into a web on the flume beneath, as in the pool.
	vec2 warp = tilt * 0.10;
	float web = min(texture(caustic_tex, m * vec2(0.95, 0.55) + warp).r, texture(caustic_tex, slow * vec2(0.80, 0.50) + 0.37 - warp).r);
	web = pow(web, 1.4) * 2.2 * body;
	// Lit fibreglass shines up through the water.
	vec3 shine = glow_color * (0.16 + 0.42 * web + 0.10 * front) * body;
	vec3 through = bg * mix(vec3(1.0), water_color, body * 0.75) * (1.0 + web * 0.45) + shine;

	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);
	ALBEDO = vec3(0.90, 0.95, 0.95) * froth;
	EMISSION = through * (1.0 - fresnel * film * 0.7) * (1.0 - froth * 0.80) + glow_color * froth * 0.24;
	ROUGHNESS = mix(0.05, 0.6, froth);
	SPECULAR = 0.55 * film;
	// Before the weir (negative time) it takes over gradually from the water in the start tub.
	ALPHA = smoothstep(-0.30, -0.03, UV.y);
}
