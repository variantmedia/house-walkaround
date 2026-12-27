shader_type spatial;
render_mode blend_add, depth_draw_never, shadows_disabled, specular_schlick_ggx, ambient_light_disabled;
// The wet line along the lower lid. Water has no colour of its own: all that is ever seen of it is light it throws back.
#include "res://shaders/person/fire_glint.gdshaderinc"

void fragment() {
	if (faded(FRAGCOORD.xy)) {
		discard;
	}
	// It thins to nothing at both edges.
	float cover = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.75, UV.y) * smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.90, UV.x);
	ALBEDO = vec3(0.0);
	ROUGHNESS = 0.14;
	SPECULAR = 0.5;
	ALPHA = cover * 0.9;
	EMISSION = glint(VERTEX, NORMAL, VIEW, INV_VIEW_MATRIX) * 0.8;
}
