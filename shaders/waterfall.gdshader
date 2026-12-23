shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_lambert_wrap, specular_schlick_ggx;
// A free-falling sheet. UV.x = metres across, UV.y = seconds since the water left
// the pool above, so patterns moving evenly in UV fall with real acceleration.
// Vertex colour (x1.6): r = towards the edge, g = how far it has fallen, b = layer.
uniform sampler2D streak_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 body_color : source_color = vec3(0.62, 0.86, 0.86);
uniform vec3 under_glow : source_color = vec3(0.20, 0.75, 0.68);
uniform float glow = 0.10;
uniform float raggedness = 1.0;
uniform float whiteness = 1.0;
varying vec3 tone;
varying vec3 across;
varying vec3 along;

float body_thickness(vec2 uv, float fallen, float layer) {
	vec2 q = vec2(uv.x, uv.y - TIME);
	float ropes = textureLod(streak_tex, vec2(q.x * 0.95 + layer * 0.37, q.y * 0.62), 0.0).r;
	float swell = textureLod(noise_tex, vec2(q.x * 0.55, q.y * 0.9), 0.0).r;
	return ropes * 0.65 + swell * 0.45;
}

void vertex() {
	tone = COLOR.rgb * 1.6;
	// The sheet flaps and bulges more the further it falls.
	float t = body_thickness(UV, tone.g, tone.b);
	float flap = textureLod(noise_tex, vec2(UV.x * 0.22 + tone.b * 0.3, (UV.y - TIME) * 0.55), 0.0).r - 0.5;
	VERTEX += NORMAL * ((t - 0.5) * 0.030 + flap * 0.075 * tone.g) * smoothstep(0.0, 0.25, tone.g + 0.08);
	across = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	along = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(BINORMAL, 0.0)).xyz);
}

void fragment() {
	float fallen = clamp(tone.g, 0.0, 1.0);
	vec2 q = vec2(UV.x + tone.b * 0.7, UV.y - TIME);
	vec4 broad = texture(streak_tex, q * vec2(0.95, 0.62));
	vec4 tight = texture(streak_tex, q * vec2(2.6, 1.05) + 0.31);
	float thick = body_thickness(UV, fallen, tone.b);

	// Holes open as the sheet stretches thin; its edges pull together into ropes.
	float rim = smoothstep(0.80, 0.94, tone.r) * smoothstep(1.02, 0.97, tone.r);
	float hold = thick + rim * 0.55 + (1.0 - fallen) * 0.62 - tone.b * 0.10;
	float tear = mix(0.12, 0.86, pow(fallen, 1.6)) * raggedness;
	float sheet = smoothstep(tear, tear + 0.13, hold + tight.g * 0.18);
	float lip = smoothstep(tear + 0.22, tear + 0.10, hold + tight.g * 0.18) * sheet;   // bright bead round each hole
	sheet *= smoothstep(1.0, 0.965, tone.r + (broad.g - 0.5) * 0.10 * fallen);

	// Relief from the ropes and threads catches the lamps.
	float dx = dFdx(UV.x), e = 0.004;
	float hx = (texture(streak_tex, (q + vec2(e, 0.0)) * vec2(0.95, 0.62)).r - broad.r) / e * 0.010 + (texture(streak_tex, (q + vec2(e, 0.0)) * vec2(2.6, 1.05) + 0.31).g - tight.g) / e * 0.0035;
	float hy = (texture(noise_tex, vec2(q.x * 0.55, (q.y + 0.02) * 0.9)).r - texture(noise_tex, vec2(q.x * 0.55, q.y * 0.9)).r) * 2.2;
	vec3 n = normalize(NORMAL - across * clamp(hx, -1.6, 1.6) - along * clamp(hy, -0.8, 0.8));
	NORMAL = n;

	float froth = smoothstep(0.62, 1.05, tight.g * 0.55 + broad.r * 0.55 + fallen * 0.34) * mix(0.25, 1.0, fallen) * whiteness;
	float ndv = clamp(abs(dot(n, VIEW)), 0.0, 1.0);
	float fresnel = 0.03 + 0.97 * pow(1.0 - ndv, 4.0);
	ALBEDO = mix(body_color * 0.55, vec3(0.92, 0.97, 0.97), froth);
	ALPHA = clamp(sheet * (0.07 + thick * 0.16 + fresnel * 0.60 + froth * 0.80 + lip * 0.45 + rim * 0.22), 0.0, 0.97);
	ROUGHNESS = mix(0.07, 0.5, froth);
	SPECULAR = 0.7;
	BACKLIGHT = vec3(0.50, 0.66, 0.64) * (0.4 + froth * 0.6);
	EMISSION = under_glow * glow * (0.25 + fallen * fallen) * (0.35 + froth + lip * 0.6);
}
