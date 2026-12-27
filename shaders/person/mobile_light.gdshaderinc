// The Mobile renderer can lose every lamp on a surface that leaves its lighting to the engine (seen on the software
// renderer: her clothes went black while her skin, which works out its own light, was right). So on that renderer
// everything she wears works out its own too. The others keep the engine's.
#if CURRENT_RENDERER == RENDERER_MOBILE
void light() {
	float facing = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += facing * ATTENUATION * LIGHT_COLOR / PI;
	vec3 half_way = normalize(LIGHT + VIEW);
	float a = max(ROUGHNESS * ROUGHNESS, 0.02);
	float n = max(dot(NORMAL, half_way), 0.0);
	float d = n * n * (a * a - 1.0) + 1.0;
	SPECULAR_LIGHT += facing * a * a / (PI * d * d) * 0.04 * 0.25 / max(max(dot(LIGHT, half_way), 0.1) * max(ROUGHNESS, 0.1), 0.05) * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
}
#endif
