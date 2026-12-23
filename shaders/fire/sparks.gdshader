shader_type particles;
// Sparks, embers and flakes of ash riding the simulated air. Each has its own
// weight, cools as it flies, and lights up again if it passes through a flame.
#include "res://shaders/fire/fire_common.gdshaderinc"
uniform vec4 lines[16];                 // log ends in world space, as in the simulation
uniform int line_count = 0;
uniform vec3 inlet = vec3(0.0);         // where flakes are drawn in from, for ash
uniform vec3 inlet_across = vec3(0.0);
uniform float ash = 0.0;
uniform float size = 0.004;
uniform float weight = 5.0;             // 1/s: how quickly it takes up the speed of the air
uniform float cooling = 0.8;
uniform float floor_y = 0.05;
uniform float manual = 0.0;             // 1: only what the script throws
uniform vec3 eye_way = vec3(1.0, 0.0, 0.0);  // roughly towards the viewer
uniform mat3 flow_dir = mat3(1.0);
uniform vec4 pit = vec4(0.0);           // outdoor pit: centre x, z, radius, ground outside it
uniform vec2 wind = vec2(0.0);
uniform float heft = 1.0;               // share of gravity it feels: light embers float
uniform float survive = 0.16;           // share that gets clear of the wood

float rnd(inout uint s) { s = s * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u; return float((w >> 22u) ^ w) / 4294967295.0; }

void start() {
	uint s = NUMBER * 7919u + RANDOM_SEED;
	float pick = rnd(s), a = rnd(s), b = rnd(s), c = rnd(s), d = rnd(s);
	CUSTOM = vec4(0.55 + 0.40 * a, 0.0, b, 0.0);       // heat, age, own random, spin
	TRANSFORM[0] = vec4(1.0, 0.0, 0.0, 0.0); TRANSFORM[1] = vec4(0.0, 1.0, 0.0, 0.0); TRANSFORM[2] = vec4(0.0, 0.0, 1.0, 0.0);
	if (RESTART_POSITION) {
		if (manual > 0.5) ACTIVE = false;
		if (ash > 0.5 && pick < 0.45) {
			TRANSFORM[3].xyz = inlet + inlet_across * (a * 2.0 - 1.0) + vec3(0.0, 0.03 + 0.40 * b * b, 0.0);
			CUSTOM.x = 0.0;
		} else {
			int i = min(int(rnd(s) * float(line_count / 2)), line_count / 2 - 1) * 2;
			TRANSFORM[3].xyz = mix(lines[i].xyz, lines[i + 1].xyz, 0.12 + 0.76 * a) + vec3(b - 0.5, 0.6, c - 0.5) * 0.17;
		}
	}
	if (RESTART_VELOCITY) VELOCITY = (vec3(a, b, c) - 0.5) * vec3(1.2, 0.8, 1.2) + vec3(0.0, 0.5 * d, 0.0);
	COLOR = vec4(0.0);
}

void process() {
	CUSTOM.y += DELTA;
	vec3 uvw = fire_at(TRANSFORM[3].xyz);
	bool inside = all(greaterThan(uvw, vec3(0.01))) && all(lessThan(uvw, vec3(0.99))) && fire_live > 0.5;
	vec3 air = inside ? flow_dir * textureLod(flow_tex, uvw, 0.0).xyz : vec3(0.0, 0.05, 0.0);
	if (!inside && pit.z > 0.0) {
		// Above the simulated part the column of hot air widens, slows and bends with the wind
		vec3 q = TRANSFORM[3].xyz - vec3(pit.x, pit.w, pit.y);
		float up = max(q.y - 0.6, 0.0), wide = 0.32 + 0.16 * up;
		vec2 off = q.xz - wind * 0.45 * up;
		float core = exp(-dot(off, off) / (wide * wide)) * smoothstep(0.2, 0.8, q.y);
		air = vec3(wind.x, 0.0, wind.y) + vec3(0.0, 2.3 / (1.0 + 0.30 * up), 0.0) * core;
	}
	float gas = inside ? textureLod(fire_tex, uvw, 0.0).r : 0.0;
	float own_weight = weight * (0.5 + 1.2 * CUSTOM.z);
	vec3 flutter = textureLod(noise_tex, TRANSFORM[3].xyz * 1.7 + vec3(CUSTOM.z * 7.0, TIME * 0.4, 0.0), 0.0).rgb - 0.5;
	VELOCITY += (air + flutter * (0.6 + 1.6 * ash) - VELOCITY) * (1.0 - exp(-own_weight * DELTA));
	VELOCITY.y -= 9.81 * DELTA * mix(heft * (0.4 + 1.2 * CUSTOM.z), 0.05, ash);
	float ground = floor_y;
	if (pit.z > 0.0 && distance(TRANSFORM[3].xz, pit.xy) > pit.z) ground = pit.w;
	if (TRANSFORM[3].y < ground && VELOCITY.y < 0.0) { VELOCITY *= vec3(0.55, -0.35, 0.55); TRANSFORM[3].y = ground; }
	CUSTOM.x += (gas * 1.1 - CUSTOM.x) * (gas > CUSTOM.x ? 7.0 : cooling * (0.6 + CUSTOM.z)) * DELTA;
	float speed = length(VELOCITY), left = 1.0 - smoothstep(0.75, 1.0, CUSTOM.y / LIFETIME);
	float wide = size * (0.55 + 0.9 * CUSTOM.z) * left;
	if (ash > 0.5) {
		CUSTOM.w += DELTA * (1.0 + speed * 3.0);
		float turn = CUSTOM.w * (2.0 + 3.0 * CUSTOM.z);
		mat3 spin = mat3(vec3(cos(turn), 0.0, sin(turn)), vec3(sin(turn) * 0.7, 0.71, -cos(turn) * 0.7), vec3(-sin(turn) * 0.7, 0.71, cos(turn) * 0.7));
		TRANSFORM[0].xyz = spin[0] * wide; TRANSFORM[1].xyz = spin[1] * wide; TRANSFORM[2].xyz = spin[2] * wide;
	} else {
		// Drawn as the streak it leaves in the eye
		vec3 along = speed > 0.02 ? VELOCITY / speed : vec3(0.0, 1.0, 0.0);
		vec3 side = normalize(cross(along, eye_way)), out_way = cross(side, along);
		TRANSFORM[0].xyz = side * wide; TRANSFORM[1].xyz = along * wide * (1.0 + min(speed * 3.0, 9.0)); TRANSFORM[2].xyz = out_way * wide;
	}
	COLOR = vec4(incandescent(CUSTOM.x) * smoothstep(0.22, 0.45, CUSTOM.x), left);
	if (ash < 0.5 && CUSTOM.x < 0.20) ACTIVE = false;
	// Most would-be sparks never leave the wood
	if (ash < 0.5 && weight > 5.0 && CUSTOM.y <= DELTA * 1.5 && fract(CUSTOM.z * 91.7) > survive) ACTIVE = false;
}
