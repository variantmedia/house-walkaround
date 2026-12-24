shader_type spatial;
render_mode diffuse_burley;
// The mirrors behind the bar and in the hall. Each room was photographed once from its glass (see MIRROR in bar.py
// and HALL_MIRROR in touches.py), and each ray that bounces off the glass looks up where it would meet that
// picture. It costs one texture read and works on every renderer; anything that moves is not in it.
uniform sampler2D room_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 eye;                 // where the picture was taken, in the world
uniform float spread = 1.19;      // tangent of half its vertical angle
uniform float aspect = 1.7778;
uniform float room_depth = 3.6;   // distance of most of what is in it
uniform float brightness = 0.62;
uniform float foxing = 1.0;       // how badly the silvering has aged
varying vec3 place;
varying vec3 across;
varying vec3 out_way;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_way = normalize((MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	across = normalize((MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
}

void fragment() {
	vec3 look = normalize(place - CAMERA_POSITION_WORLD);
	vec3 bounce = reflect(look, normalize(out_way));
	float ahead = max(dot(bounce, out_way), 0.05);
	vec3 hit = place + bounce * (room_depth / ahead) - eye;
	float deep = max(dot(hit, out_way), 0.1);
	// Facing out of the glass, the picture's right is the shelf's left.
	vec2 at = vec2(-dot(hit, across) / (deep * spread * aspect), -hit.y / (deep * spread)) * 0.5 + 0.5;
	at = clamp(at, vec2(0.01), vec2(0.99));
	// Old silvering: a little soft, a little smoky, foxed towards the edges.
	float fox = smoothstep(0.62, 0.80, texture(noise_tex, UV * 1.7).r * 0.6 + texture(noise_tex, UV * 6.3).r * 0.4) * foxing;
	vec3 seen = textureLod(room_tex, at, 1.2 + fox * 3.0).rgb;
	ALBEDO = vec3(0.03, 0.025, 0.02);
	EMISSION = seen * vec3(1.0, 0.95, 0.86) * brightness * (1.0 - 0.45 * fox);
	ROUGHNESS = 0.12 + fox * 0.4;
	SPECULAR = 0.04;
}
