shader_type spatial;
render_mode unshaded, shadows_disabled;
// Not drawn at all: stands in for a surface while something else is drawn in its place.

void vertex() {
	POSITION = vec4(2.0, 2.0, 2.0, 1.0);
}
