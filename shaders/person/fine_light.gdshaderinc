// Used by the finer version of her skin, eyes and hair.
//
// The house is lit by lamps and a fire far more orange than a face could stand: a camera or an eye would have grown used
// to it, while the picture has not. So on her alone part of the colour is taken out of each light, never its strength.
uniform float used_to = 0.34; // 0 the light as it is, 1 all light is white

vec3 eased(vec3 light) {
	return mix(light, vec3(dot(light, vec3(0.2126, 0.7152, 0.0722))), used_to);
}

float shine(float nh, float nl, float nv, float rough) {
	float a = rough * rough;
	float a2 = a * a;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float k = a * 0.5;
	return a2 / (PI * d * d) * 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
}
