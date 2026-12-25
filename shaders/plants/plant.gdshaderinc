// How a plant moves. scripts/world/greenery.gd simulates every plant as a damped
// spring of its own; this bends the mesh to match and adds the parts too small
// or too fast to simulate: boughs, leaves and whatever is being touched.
//
// Vertex colour (rgb scaled by 1/1.6 on export): r = how far along its own stalk
// or bough a vertex sits, g = ambient occlusion, b = which stalk or bough.
// a packs two numbers in 4 bits each: which leaf, and how far along that leaf.
global uniform float game_time;
global uniform float wind_strength;
// Two texels a plant. State: lean.xz and its speed, then shiver, press, wind and warmth.
// Roots: where it is rooted and how tall it stands, then stem curve, bough Hz, leaf Hz and how much it gives to touch.
uniform sampler2D plant_state : filter_nearest, repeat_disable;
uniform sampler2D plant_roots : filter_nearest, repeat_disable;
// What has been pushed aside around the player: displacement.xz and its speed, wrapped every touch_rect.z metres.
uniform sampler2D touch_field : filter_linear, repeat_enable;
uniform vec4 touch_rect = vec4(0.0, 0.0, 10.24, -100.0); // centre x, z, size, floor height
uniform float plants_live = 0.0;
uniform float bough_amp = 0.03;   // metres a bough or stalk tip travels in a strong gust
uniform float leaf_amp = 0.02;    // metres a leaf tip flutters
uniform float bough_lag = 0.10;   // seconds a bough trails behind the trunk
instance uniform float plant_id = 0.0;

const int PLANTS_PER_ROW = 128;

float hash1(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

// Moves a world-space vertex and tilts its normal. Returns the shiver, for shading.
float sway(inout vec3 world, inout vec3 normal, float id, vec4 c, bool rigid) {
	if (id < 0.5) {
		return 0.0;
	}
	int n = int(id + 0.5);
	ivec2 cell = ivec2((n % PLANTS_PER_ROW) * 2, n / PLANTS_PER_ROW);
	vec4 root = texelFetch(plant_roots, cell, 0);
	vec4 kind = texelFetch(plant_roots, cell + ivec2(1, 0), 0);
	vec4 lean = vec4(0.0);
	vec4 mood = vec4(0.0);
	if (plants_live > 0.5) {
		lean = texelFetch(plant_state, cell, 0);
		mood = texelFetch(plant_state, cell + ivec2(1, 0), 0);
	}
	vec3 rel = world - root.xyz;
	float len = length(rel);
	float along = clamp(len / max(root.w, 0.01), 0.0, 1.4);
	// The stem leans as one, its tip a moment behind its foot.
	vec2 bend = lean.xy - lean.zw * 0.045 * along;
	vec3 off = vec3(bend.x, 0.0, bend.y) * pow(along, rigid ? 1.0 : kind.x) * root.w;
	float shiver = mood.x * wind_strength;
	if (!rigid) {
		float bough = clamp(c.r * 1.6, 0.0, 1.0);
		float phase = c.b * 1.6 * 61.0 + id * 1.7;
		float leaf_code = floor(c.a * 255.0 + 0.5);
		float leaf = floor(leaf_code / 16.0);
		float flutter = mod(leaf_code, 16.0) / 15.0;
		// Boughs swing on their own time and trail the trunk.
		float hz = kind.y * (0.75 + 0.5 * hash1(phase));
		float up = sin(6.2832 * hz * game_time + phase) + 0.4 * sin(6.2832 * hz * 2.17 * game_time + phase * 1.9);
		float side = sin(6.2832 * hz * 0.83 * game_time + phase * 2.7);
		vec3 across = normalize(vec3(-rel.z, 0.0, rel.x) + vec3(1e-4, 0.0, 0.0));
		off += (vec3(0.0, 0.62 * up, 0.0) + across * (0.55 * side)) * bough * bough_amp * (0.10 * mood.z + shiver);
		off -= vec3(lean.z, 0.0, lean.w) * (bough * bough_lag * root.w * 0.5);
		// Leaves flutter fastest, and stream away from the wind.
		float lp = leaf * 2.399 + phase;
		float lz = kind.z * (0.7 + 0.6 * hash1(lp));
		float beat = sin(6.2832 * lz * game_time + lp - flutter * 1.4) + 0.5 * sin(6.2832 * lz * 1.63 * game_time + lp * 1.3);
		float quiver = shiver * (0.45 + 0.55 * sin(game_time * 1.3 + lp * 0.7));
		off += normal * (beat * flutter * leaf_amp * quiver);
		normal = normalize(normal + across * (beat * flutter * quiver * 0.45) + vec3(bend.x, 0.0, bend.y) * (0.5 * along));
	}
	// Leaves and stems part round whatever pushes through them.
	vec2 away = abs(world.xz - touch_rect.xy);
	float reach = smoothstep(touch_rect.z * 0.48, touch_rect.z * 0.40, max(away.x, away.y));
	float level = smoothstep(-0.7, -0.2, world.y - touch_rect.w) * smoothstep(2.25, 1.75, world.y - touch_rect.w);
	if (plants_live > 0.5 && reach * level * kind.w > 0.0) {
		vec4 push = textureLod(touch_field, world.xz / touch_rect.z, 0.0);
		float give = clamp(along * 1.5 - 0.08, 0.0, 1.0) * kind.w * reach * level;
		off += vec3(push.x, -0.35 * length(push.xy), push.y) * give;
	}
	// Nothing stretches: every point keeps its distance from the root.
	vec3 moved = rel + off;
	moved *= len / max(length(moved), 1e-4);
	// Trodden grass lies down.
	moved.y *= 1.0 - 0.82 * mood.y;
	moved.xz *= 1.0 + 0.55 * mood.y;
	world = root.xyz + moved;
	return shiver;
}
