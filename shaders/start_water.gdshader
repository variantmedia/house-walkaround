shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// The pool in the slide's start tub. It boils where the jets dive in, settles towards the
// middle, then is drawn out over the weir, where the flume's own water takes over.
// UV = metres in x and z. Vertex colour (x1.6): r = nearing the weir, g = towards the middle, b = opacity.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D foam_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D caustic_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 jets[2];               // x, z where each jet lands; its heading
uniform vec3 glow_color : source_color = vec3(0.62, 0.95, 0.92);
uniform vec3 water_color : source_color = vec3(0.56, 0.90, 0.92);
uniform float flow = 0.42;          // m/s through the tub
varying vec3 tone;

// How hard the water boils here, 0 to 1.
float boil(vec2 p) {
	float b = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 d = p - jets[i].xy;
		float along = dot(d, jets[i].zw);
		float across = dot(d, vec2(-jets[i].w, jets[i].z));
		// Bubbles are driven on ahead of the jet before they rise.
		along -= clamp(along, 0.0, 0.16);
		b += exp(-(along * along + across * across) / 0.013);
	}
	return clamp(b, 0.0, 1.0);
}

float swell(vec2 p, float strength) {
	float a = textureLod(noise_tex, p * 1.9 + vec2(TIME * 0.31, -TIME * 0.23), 1.0).r;
	float b = textureLod(noise_tex, p * 2.7 - vec2(TIME * 0.27, TIME * 0.35), 1.0).r;
	return (a + b - 1.0) * (0.010 + 0.050 * strength);
}

void vertex() {
	tone = COLOR.rgb * 1.6;
	float b = boil(UV) * (1.0 - tone.r);
	VERTEX.y += (swell(UV, b) + 0.014 * b) * smoothstep(0.0, 0.12, tone.g) * (1.0 - tone.r * 0.8);
}

void fragment() {
	float b = boil(UV);
	float weir = clamp(tone.r, 0.0, 1.0);
	// The pattern drifts to the weir in two copies that swap before they stretch.
	float beat = TIME * 0.8 + texture(noise_tex, UV * 0.4).r * 0.6;
	float a0 = fract(beat), a1 = fract(beat + 0.5), swap = abs(a0 * 2.0 - 1.0);
	vec2 v = vec2(flow * (1.0 + 1.6 * weir), 0.0);
	for (int i = 0; i < 2; i++) {
		vec2 d = UV - jets[i].xy;
		v += (jets[i].zw * 0.35 + normalize(d + 0.001) * 0.20) * exp(-dot(d, d) / 0.05);
	}
	vec2 q0 = UV - v * (a0 - 0.5) / 0.8, q1 = UV - v * (a1 - 0.5) / 0.8 + 0.37;
	vec2 n0 = texture(normal_tex, q0 * 1.5).xy + texture(normal_tex, q0 * 4.1 + TIME * 0.05).xy - 1.0;
	vec2 n1 = texture(normal_tex, q1 * 1.5).xy + texture(normal_tex, q1 * 4.1 - TIME * 0.05).xy - 1.0;
	vec2 tilt = mix(n0, n1, swap) * (0.22 + 1.15 * b + 0.35 * weir);
	vec2 e = vec2(0.02, 0.0);
	tilt += vec2(swell(UV + e.xy, b) - swell(UV - e.xy, b), swell(UV + e.yx, b) - swell(UV - e.yx, b)) / 0.04;
	vec3 up = normalize(vec3(-tilt.x, 1.0, -tilt.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(FRONT_FACING ? up : -up, 0.0)).xyz);

	vec3 l0 = texture(foam_tex, q0 * 2.0).rgb, l1 = texture(foam_tex, q1 * 2.0).rgb;
	vec3 lace = mix(l0, l1, swap);
	float small = mix(texture(foam_tex, q0 * 5.2).g, texture(foam_tex, q1 * 5.2).g, swap);
	float drift = exp(-max(UV.x - min(jets[0].x, jets[1].x), 0.0) * 5.0);
	float cover = clamp(b * 1.05 + 0.20 * drift + 0.16 * smoothstep(0.16, 0.0, tone.g) + 0.10 * weir, 0.0, 0.97);
	float froth = smoothstep(1.0 - cover, 1.0 - cover * 0.45 + 0.15, lace.r * 0.66 + small * 0.34) * smoothstep(0.04, 0.30, cover);

	vec2 bend = tilt * 0.030 * clamp(2.0 / max(-VERTEX.z, 0.5), 0.2, 2.0);
	vec3 bg = textureLod(screen_tex, SCREEN_UV + bend, b * 2.0).rgb;
	float web = min(texture(caustic_tex, q0 * 1.55 + tilt * 0.10).r, texture(caustic_tex, q1 * 1.30 - tilt * 0.10).r);
	web = pow(web, 1.4) * 1.7;
	// Fine bubbles under the jets turn the water milky.
	float milk = b * (0.45 + 0.55 * small) * 0.75;
	vec3 through = bg * water_color * (1.0 + web * 0.45) + glow_color * (0.08 + 0.30 * web);
	through = mix(through, glow_color * (0.32 + 0.25 * lace.g), milk);
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);
	ALBEDO = vec3(0.90, 0.95, 0.95) * froth;
	EMISSION = through * (1.0 - fresnel * 0.7) * (1.0 - froth * 0.80) + glow_color * froth * 0.24;
	ROUGHNESS = mix(0.05, 0.6, froth);
	SPECULAR = 0.55;
	ALPHA = clamp(tone.b, 0.0, 1.0);
}
