shader_type sky;
// Dusk panorama (square-root encoded) with a sharp moon disc on top.
uniform sampler2D panorama : filter_linear, repeat_enable;
uniform sampler2D moon_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 moon_dir = vec3(0.41, 0.33, -0.85);
uniform float moon_size = 0.0155;
uniform float energy = 1.0;
uniform float moon_energy = 5.0;
void sky() {
	vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) / TAU + 0.5, acos(clamp(EYEDIR.y, -1.0, 1.0)) / PI);
	vec3 c = textureLod(panorama, uv, 0.0).rgb;
	c *= c;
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
