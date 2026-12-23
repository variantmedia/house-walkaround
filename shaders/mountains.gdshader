shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Distant forested ridges: canopy texture up close, haze with distance.
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic;
uniform vec3 low_color : source_color = vec3(0.045, 0.075, 0.06);
uniform vec3 high_color : source_color = vec3(0.10, 0.11, 0.13);
uniform vec3 haze_color : source_color = vec3(0.25, 0.31, 0.45);
uniform float haze_distance = 2600.0;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(noise_tex, world.xz * 0.031).r;
	float b = texture(noise_tex, world.xz * 0.0057).r;
	float c = texture(noise_tex, world.xz * 0.12).r;
	float canopy = a * 0.5 + b * 0.5;
	vec3 col = mix(low_color, high_color, smoothstep(0.35, 0.9, canopy * 0.6 + smoothstep(40.0, 380.0, world.y) * 0.6));
	float d = length(world - CAMERA_POSITION_WORLD);
	float haze = 1.0 - exp(-d / haze_distance);
	haze = clamp(haze + smoothstep(20.0, -70.0, world.y) * smoothstep(90.0, 500.0, d) * 0.35, 0.0, 0.93);
	ALBEDO = col * (0.35 + 1.1 * c) * (1.0 - haze);
	EMISSION = haze_color * haze * 0.36;
	ROUGHNESS = 1.0;
}
