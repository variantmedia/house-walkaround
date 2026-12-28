shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
// A fir far off, on Balanced and High: one card that turns to face the view, showing whichever side of the tree that is.
// The sheets hold four trees (rows) from eight sides (columns), without light, painted by tools/pipeline/impostor.py.
// Per-instance custom data: x = a number that decides which tree this is and how it differs from its neighbours.
#include "moonlit.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D form_tex : filter_linear_mipmap, repeat_disable; // r = right, g = up, b = open to the sky
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float brightness = 2.2;
uniform float cutoff = 0.36;
uniform vec4 wide = vec4(0.4); // how wide and tall each tree's picture is, for a tree a metre tall
uniform vec4 tall = vec4(1.0);
uniform vec2 swap = vec2(44.0, 52.0); // as in fir_fine.gdshader
// Which tree. The stand-in for one near by is that very tree; below 0 it picks for itself and is always there.
instance uniform float kind = -1.0;
const vec2 SHEET = vec2(8.0, 4.0);
const vec2 EDGE = vec2(6.0 / 192.0, 6.0 / 512.0); // the margin round each picture
varying vec3 v_tint;
varying float v_thin;
varying flat vec3 v_cells; // row, side, the next side
varying flat vec2 v_mix;   // how much of the next side, how much of the tree is here
varying float v_shade;    // how much the trees round it leave of the light
varying vec3 v_right;
varying vec3 v_out;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	float n = INSTANCE_CUSTOM.x;
	bool free = kind < -0.5;
	vec4 r = fract(n * vec4(17.31, 41.77, 83.13, 151.9));
	int k = free ? (r.x < 0.40 ? 0 : (r.x < 0.72 ? 1 : (r.x < 0.90 ? 2 : 3))) : int(kind + 0.5);
	vec3 away = vec3(eye.x - root.x, 0.0, eye.z - root.z);
	v_out = normalize(away + vec3(0.0, 0.0, 1e-4));
	v_right = vec3(v_out.z, 0.0, -v_out.x);
	// Which side of the tree faces us, by its own bearings.
	vec3 own = v_out * mat3(MODEL_MATRIX);
	float side = (atan(own.x, own.z) / TAU + 1.0) * SHEET.x;
	float part = fract(side);
	v_cells = vec3(float(k), mod(floor(side), SHEET.x), mod(floor(side) + 1.0, SHEET.x));
	v_mix = vec2(smoothstep(0.25, 0.75, part), free ? 1.0 : gone(root, eye, swap));
	float size = length(MODEL_MATRIX[1].xyz);
	vec2 grow = free ? vec2(mix(0.85, 1.35, r.y), mix(0.80, 1.18, r.z)) : vec2(1.0);
	vec2 at = vec2(VERTEX.x * wide[k] * grow.x, VERTEX.y * tall[k] * grow.y) * size;
	at.x += free ? at.y * (r.w - 0.5) * 0.07 : 0.0; // few trees stand quite straight
	vec3 world = root + v_right * at.x + vec3(0.0, at.y, 0.0);
	if (v_mix.y <= 0.0) {
		world = root;
	}
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = mat3(VIEW_MATRIX) * v_out;
	// In a forest only the tops stand in the light.
	v_shade = free ? mix(0.12, 1.0, smoothstep(0.05, 0.95, VERTEX.y)) : 1.0;
	v_tint = mix(tint, tint_b, r.w) * brightness * (free ? mix(0.55, 0.95, r.y) : 1.0);
}

void fragment() {
	float grain = sieve(FRAGCOORD.xy);
	float side = fract(grain * 7.0 + 0.5) < v_mix.x ? v_cells.z : v_cells.y;
	vec2 uv = (vec2(side, v_cells.x) + mix(EDGE, 1.0 - EDGE, UV)) / SHEET;
	vec2 dx = dFdx(UV) / SHEET;
	vec2 dy = dFdy(UV) / SHEET;
	vec4 t = textureGrad(albedo_tex, uv, dx, dy);
	vec3 form = textureGrad(form_tex, uv, dx, dy).rgb;
	vec2 size = vec2(textureSize(albedo_tex, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dx * size, dx * size), dot(dy * size, dy * size))));
	float cover = clamp(t.a * (1.0 + lod * 0.45), 0.0, 1.0);
	if (v_mix.y < 1.0 && grain >= v_mix.y) {
		cover = 0.0;
	}
	ALPHA = cover;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	vec2 lean = form.rg * 2.0 - 1.0;
	vec3 n = v_right * lean.x + vec3(0.0, lean.y, 0.0) + v_out * sqrt(max(0.04, 1.0 - dot(lean, lean)));
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
	ALBEDO = by_moon(t.rgb * v_tint) * mix(0.75, 1.0, form.b) * v_shade;
	// Its own boughs shade it, since no shadow map reaches this far.
	v_thin = form.b * form.b * v_shade;
	AO = form.b;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	EMISSION = ALBEDO * sky_light * sky_amount * form.b;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	vec3 power = LIGHT_COLOR * ATTENUATION / PI;
	float against = pow(clamp(dot(-LIGHT, VIEW) * 0.5 + 0.5, 0.0, 1.0), 4.0);
	DIFFUSE_LIGHT += power * (clamp((facing + 0.45) / 2.1025, 0.0, 1.0) + through * v_thin * (0.35 + against) * clamp(0.6 - facing, 0.0, 1.0));
	if (LIGHT_IS_DIRECTIONAL) {
		float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		SPECULAR_LIGHT += power * silver * against * v_thin * (0.35 + edge);
	}
}
