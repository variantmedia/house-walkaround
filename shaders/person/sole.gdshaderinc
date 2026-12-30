// Metres inside the outline of a sole, toe toward +y. Below 0 outside it.
float sole(vec2 p) {
	// Boots turn in a little toward the toe.
	p.x -= 0.010 * smoothstep(0.0, 0.10, p.y);
	float half_ = mix(0.036, 0.050, smoothstep(-0.045, 0.060, p.y));
	half_ = mix(half_, 0.030, smoothstep(-0.105, 0.0, p.y) * smoothstep(0.045, 0.0, p.y) * 0.55);
	vec2 a = vec2(p.x, p.y - clamp(p.y, -0.083, 0.070));
	return half_ - length(a);
}
