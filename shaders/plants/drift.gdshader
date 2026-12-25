shader_type particles;
render_mode disable_velocity;
// Petals and leaves on the air: they rock and slip sideways as they fall, are
// carried by the same wind that shook them loose, then lie where they land.
// CUSTOM: x = height of the ground below, y = size, z = seed, w = age.
global uniform float game_time;
uniform vec2 wind = vec2(0.0);
uniform float sink = 0.55;   // metres a second in still air

void process() {
	float seed = CUSTOM.z * 40.0;
	CUSTOM.w += DELTA;
	float age = CUSTOM.w;
	vec3 at = TRANSFORM[3].xyz;
	bool down = at.y <= CUSTOM.x + 0.006;
	float rock = age * (3.4 + 1.6 * fract(seed * 1.7)) + seed;
	float heavy = mix(1.0, 2.2, smoothstep(0.018, 0.034, CUSTOM.y));   // leaves come down faster than petals
	vec3 aim = vec3(wind.x * 0.75, -sink * heavy * (0.75 + 0.5 * fract(seed * 3.1)) * (0.55 + 0.45 * abs(sin(rock))), wind.y * 0.75);
	aim.xz += vec2(cos(seed), sin(seed)) * cos(rock) * 0.45;
	if (down) {
		// Caught by the ground; only a strong gust slides it a little.
		aim = vec3(wind.x, 0.0, wind.y) * 0.04 * smoothstep(0.8, 1.3, length(wind));
		VELOCITY = aim;
		at.y = CUSTOM.x + 0.005;
	} else {
		VELOCITY = mix(VELOCITY, aim, 1.0 - exp(-DELTA * 3.0));
	}
	at += VELOCITY * DELTA;
	float tip = down ? 0.10 : 0.9 * sin(rock);
	float spin = seed + (down ? 0.0 : age * 1.1 * (fract(seed * 5.3) - 0.5) * 4.0);
	vec3 up = normalize(vec3(cos(seed) * tip, 1.0, sin(seed) * tip));
	vec3 side = normalize(cross(up, vec3(cos(spin), 0.0, sin(spin))));
	float size = CUSTOM.y * smoothstep(0.0, 0.15, age) * smoothstep(LIFETIME, LIFETIME - 2.0, age);
	TRANSFORM = mat4(vec4(side * size, 0.0), vec4(up * size, 0.0), vec4(cross(side, up) * size, 0.0), vec4(at, 1.0));
}
