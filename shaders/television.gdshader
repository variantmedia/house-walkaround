shader_type spatial;
render_mode diffuse_burley;
global uniform float game_time;       // the built-in TIME would make every lamp nearby redraw its shadows each frame
// The television: a slow drive through the hills at dusk. The hills come from the picture; the road is drawn
// here, so it can roll towards you.
uniform sampler2D view_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float brightness = 1.5;
const float HORIZON = 0.70;

void fragment() {
	float t = game_time;
	vec2 uv = UV;
	float turn = 0.16 * sin(t * 0.11) + 0.07 * sin(t * 0.23 + 1.0);
	// Sky and hills slide a little as the road bends; the picture is shown slightly enlarged to leave room.
	vec2 far = vec2(0.5 + (uv.x - 0.5) * 0.86 + turn * 0.30, min(uv.y, HORIZON - 0.004));
	vec3 c = texture(view_tex, far).rgb;
	if (uv.y > HORIZON - 0.02) {
		float d = max((uv.y - HORIZON + 0.004) / (1.0 - HORIZON), 0.004);
		float z = 0.35 / d;                        // distance ahead
		float along = z + t * 2.2;
		float mid = 0.5 + 0.03 + turn * (1.0 - d) * (1.0 - d) * 0.9;
		float across = (uv.x - mid) / (0.012 + 0.44 * d);
		float soft = 0.03 + 0.02 / d * 0.1;
		float beam = exp(-pow(across * 0.75, 2.0)) * exp(-z * 0.28);
		float tuft = 0.8 + 0.2 * sin(along * 7.0 + across * 5.0) * sin(across * 11.0);
		vec3 ground = vec3(0.020, 0.026, 0.016) * tuft + vec3(0.16, 0.13, 0.07) * beam * 0.6;
		vec3 road = vec3(0.026, 0.026, 0.032) + vec3(0.17, 0.145, 0.10) * beam;
		vec3 g = mix(ground, road, smoothstep(1.0 + soft, 1.0 - soft, abs(across)));
		float dash = smoothstep(0.045 + soft * 0.4, 0.03, abs(across)) * smoothstep(0.52, 0.48, abs(fract(along * 0.55) - 0.5) * 2.0);
		float edge = smoothstep(0.035 + soft * 0.4, 0.015, abs(abs(across) - 0.90));
		g += (vec3(0.95, 0.72, 0.30) * dash + vec3(0.65) * edge * 0.6) * (0.10 + 0.9 * beam);
		c = mix(c, g, smoothstep(HORIZON - 0.004, HORIZON + 0.006, uv.y));
	}
	vec2 e = abs(uv - 0.5) * 2.0;
	c *= 1.0 - 0.25 * pow(clamp(max(e.x, e.y), 0.0001, 1.0), 6.0);
	ALBEDO = vec3(0.01);
	EMISSION = c * brightness;
	ROUGHNESS = 0.14;
	SPECULAR = 0.35;
}
