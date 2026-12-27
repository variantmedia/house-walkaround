float speckle(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Smooth noise over the figure.
float mottle(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(speckle(i), speckle(i + vec2(1.0, 0.0)), f.x), mix(speckle(i + vec2(0.0, 1.0)), speckle(i + vec2(1.0, 1.0)), f.x), f.y);
}
