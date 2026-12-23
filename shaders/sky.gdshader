shader_type sky;
// Dusk panorama (square-root encoded) with a sharp moon disc on top.
uniform sampler2D panorama : filter_linear, repeat_enable;
uniform sampler2D moon_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 moon_dir = vec3(0.468, 0.345, -0.82);
uniform float moon_size = 0.0155;
uniform float energy = 1.0;
uniform float moon_energy = 5.0;
void sky() {
	vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) / TAU + 0.5, acos(clamp(EYEDIR.y, -1.0, 1.0)) / PI);
	vec3 c = textureLod(panorama, uv, 0.0).rgb;
	c *= c;
	// Grade towards deep dusk blue overhead and a rose glow low on the right.
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(lum), c, 1.25) * mix(vec3(1.0, 0.86, 0.96), vec3(0.50, 0.68, 1.08), smoothstep(0.02, 0.42, EYEDIR.y));
	c *= mix(1.0, 0.62 + 1.1 * lum, 0.6);
	float dusk = exp(-max(EYEDIR.y, 0.0) * 7.0) * smoothstep(-0.2, 0.9, EYEDIR.x * 0.8 - EYEDIR.z * 0.35);
	c += vec3(0.42, 0.17, 0.14) * dusk * 0.42;
	vec3 md = normalize(moon_dir);
	vec3 mx = normalize(cross(vec3(0.0, 1.0, 0.0), md));
	vec3 my = cross(md, mx);
	vec2 mp = vec2(dot(EYEDIR, mx), dot(EYEDIR, my)) / moon_size;
	float ang = acos(clamp(dot(EYEDIR, md), -1.0, 1.0));
	float cloud = clamp((c.r - 0.10) * 2.2, 0.0, 0.55);
	c += vec3(0.62, 0.70, 0.85) * (exp(-ang * 26.0) * 0.30 + exp(-ang * 7.0) * 0.05);
	if (!AT_CUBEMAP_PASS && dot(EYEDIR, md) > 0.9 && max(abs(mp.x), abs(mp.y)) < 1.0) {
		vec4 m = texture(moon_tex, mp * vec2(-0.5, -0.5) + 0.5);
		c = mix(c, m.rgb * m.rgb * moon_energy * vec3(1.0, 0.95, 0.84), m.a * (1.0 - cloud * 0.5));
	}
	COLOR = c * energy;
}
