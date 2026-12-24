shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
global uniform float game_time;       // the built-in TIME would make every lamp nearby redraw its shadows each frame
// Dust adrift in lamplight. How brightly each mote is lit was worked out when the room was built, so a whole
// room of dust is one mesh, one draw and no lights. A mote never gets smaller than a pixel; it dims instead.
uniform float brightness = 4.0;
uniform float size = 0.0016;
varying float strength;

void vertex() {
	vec2 corner = UV * 2.0 - 1.0;
	vec3 home = VERTEX - vec3(corner * 0.004, 0.0);
	float own = COLOR.g * 10.0;        // COLOR: how well lit it is, and two random numbers of its own
	float t = game_time * 0.16 + own;
	home += vec3(sin(t + COLOR.b * 9.0), 0.7 * sin(t * 0.73 + own), cos(t * 0.81 + COLOR.b * 17.0)) * 0.11;
	home.y += 0.03 * sin(game_time * 0.6 + own * 5.0);
	vec3 eye = (MODELVIEW_MATRIX * vec4(home, 1.0)).xyz;
	float dist = -eye.z;
	float pixel = dist * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float r = max(size, pixel * 0.9);
	strength = (size * size) / (r * r) * smoothstep(0.25, 0.9, dist) * smoothstep(7.0, 3.5, dist);
	strength *= 0.55 + 0.45 * sin(game_time * (0.5 + 0.1 * own) + own * 7.0);
	POSITION = PROJECTION_MATRIX * vec4(eye + vec3(corner * r, 0.0), 1.0);
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(1.0, 0.70, 0.40) * COLOR.r * 1.6 * brightness * strength * smoothstep(1.0, 0.2, d);
}
