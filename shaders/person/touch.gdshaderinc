// Cloth and flesh laid against what they touch. PersonTouch finds where that is and says so here, for each part of her:
// see press() in scripts/person/person_touch.gd, and pressed() there, which does the same for the tests.
uniform int touches = 0;
uniform vec4 touch_at[8];   // a point of the surface, in the world, and how far round it the touch goes
uniform vec4 touch_out[8];  // which way the surface faces, and how far the touch has come on

const float PRESSED = 0.034;

// v: where the pose has a point of her, as VERTEX. Below the surface it comes up to lie on it, and what is just above
// it rounds off toward it, so that a sleeve on a table is flat underneath and not cut off.
vec3 give_way(vec3 v, mat4 model) {
	vec3 by = vec3(0.0);
	vec3 p = (model * vec4(v, 1.0)).xyz;
	for (int i = 0; i < touches; i++) {
		vec3 out_ = touch_out[i].xyz;
		vec3 from = p + by - touch_at[i].xyz;
		float d = dot(from, out_);
		if (d < 0.02 && d > -PRESSED * 1.4) {
			float wide = touch_at[i].w;
			float near = (1.0 - smoothstep(wide * 0.7, wide, length(from - out_ * d))) * smoothstep(-PRESSED * 1.4, -PRESSED, d);
			by += out_ * (0.5 * (d + sqrt(d * d + 0.000016)) - d) * near * touch_out[i].w;
		}
	}
	return touches > 0 ? v + transpose(mat3(model)) * by : v;
}
