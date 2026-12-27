shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// A page of an open book, set in type on a sheet of twelve. The one that is being turned is bent here: it lifts by its
// outer edge, stands up, and lies down on the other side with the edge last. scripts/world/thing.gd does the same sum.
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 grid = vec2(4.0, 3.0);
instance uniform float page = 0.0;         // which page of the sheet shows, and on the back of a turning one
instance uniform float back = 0.0;
instance uniform float turn = -1.0;        // how far a page has turned, 0 to 1; below 0 for one that lies still
instance uniform float wide = 0.13;        // how far it reaches from the spine

void vertex() {
	if (turn >= 0.0) {
		float r = -VERTEX.x;
		float whole = 3.14159265 * smoothstep(0.0, 1.0, turn);
		float curl = 1.5 * sin(3.14159265 * turn) * cos(3.14159265 * turn);
		vec2 p = vec2(0.0);
		float a = whole;
		for (int i = 0; i < 12; i++) {
			a = whole + curl * ((float(i) + 0.5) / 12.0 * r / wide - 0.3);
			p += vec2(-cos(a), sin(a)) * r / 12.0;
		}
		VERTEX = vec3(p.x, p.y, VERTEX.z);
		NORMAL = vec3(sin(a), cos(a), 0.0);
	}
}

void fragment() {
	bool front = turn < 0.0 || FRONT_FACING;
	float n = front ? page : back;
	vec2 uv = vec2(front ? UV.x : 1.0 - UV.x, UV.y);
	vec2 cell = vec2(mod(n, grid.x), floor(n / grid.x + 0.001));
	ALBEDO = texture(sheet, (cell + clamp(uv, 0.004, 0.996)) / grid).rgb * 0.86;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.20, 0.18, 0.14);
}
