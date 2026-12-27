shader_type spatial;
render_mode cull_disabled, diffuse_burley;
global uniform float game_time;       // the built-in TIME would make every lamp nearby redraw its shadows each frame
// Linen curtains that breathe a little below the tieback, and swing when she passes or a door lets the breeze in:
// scripts/world/curtains.gd. From outside they glow with the room behind them.
uniform sampler2D diff_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.80, 0.72, 0.58);
uniform vec3 stripe : source_color = vec3(0.35, 0.41, 0.33);
uniform vec3 panel[4];     // the middle of each panel
uniform vec4 sway[4];      // how far its tail hangs from rest, x and z, and the cloth above the tieback
varying vec3 place;
varying vec2 cloth;       // metres across, and 0 at the rod to 1 at the hem

void vertex() {
	cloth = UV;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float free = smoothstep(0.62, 1.0, UV.y) + 0.35 * smoothstep(0.05, 0.30, UV.y) * smoothstep(0.58, 0.40, UV.y);
	float t = game_time * 0.55 + at.x * 1.4;
	VERTEX.z += free * (0.010 * sin(t + UV.x * 3.0) + 0.004 * sin(t * 2.7 + UV.x * 9.0)) * (0.6 + 0.4 * sin(game_time * 0.13));
	int mine = 0;
	for (int i = 1; i < 4; i++) {
		mine = abs(at.x - panel[i].x) < abs(at.x - panel[mine].x) ? i : mine;
	}
	vec4 swing = sway[mine];
	// Held at the rod and, less firmly, by the tieback. The hem goes furthest, and the inner folds lead the outer ones.
	float down = clamp((UV.y - 0.56) / 0.44, 0.0, 1.0);
	float tail = down * down * (1.6 - 0.6 * down) + 0.10 * smoothstep(0.30, 0.56, UV.y);
	float belly = smoothstep(0.0, 0.28, UV.y) * smoothstep(0.56, 0.34, UV.y);
	float strong = length(swing.xy);
	float fold = 1.0 + 0.45 * sin(UV.x * 7.0 + float(mine) * 2.1);
	vec2 off = swing.xy * tail * fold + swing.zw * belly;
	// A ripple runs down cloth that is moving.
	off.y += strong * tail * 0.22 * sin(game_time * 5.0 - UV.y * 9.0 + UV.x * 5.0);
	VERTEX.xz += off;
	// Swinging out on a fixed edge lifts the hem.
	VERTEX.y += dot(off, off) * 0.45;
	place = at;
}

void fragment() {
	vec2 at = vec2(cloth.x, cloth.y * 2.35);
	vec3 linen = texture(diff_tex, at * 2.0).rgb;
	// Two woven bands above the hem
	float low = 2.35 * (1.0 - cloth.y);
	float band = smoothstep(0.110, 0.114, low) * smoothstep(0.150, 0.146, low) + smoothstep(0.162, 0.165, low) * smoothstep(0.173, 0.170, low);
	ALBEDO = linen * mix(tint * 1.55, stripe * 1.4, band) * mix(0.62, 1.0, COLOR.r * 1.6);
	NORMAL_MAP = texture(nor_tex, at * 2.0).rgb;
	NORMAL_MAP_DEPTH = 0.7;
	ROUGHNESS = 0.95;
	SPECULAR = 0.08;
	BACKLIGHT = vec3(0.10, 0.08, 0.055);
	float outside = step(place.z, CAMERA_POSITION_WORLD.z);
	EMISSION = vec3(1.0, 0.50, 0.18) * linen * 0.42 * outside;
}
