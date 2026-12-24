shader_type spatial;
render_mode unshaded, shadows_disabled;
global uniform float game_time;       // the built-in TIME would make every lamp nearby redraw its shadows each frame
// Tiny warm bulbs on a wire, each swelling and dimming slowly to its own time.
uniform float energy = 5.0;

varying float own;
void vertex() { own = COLOR.r; }

void fragment() {
	float face = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float breathe = 0.78 + 0.22 * sin(game_time * (0.6 + own) + own * 40.0);
	ALBEDO = mix(vec3(1.0, 0.42, 0.12), vec3(1.0, 0.72, 0.40), face) * energy * breathe;
}
