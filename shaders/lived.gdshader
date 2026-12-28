shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Paint, plaster and wood that somebody lives with. The colour and the grain are the plain material's; this adds what
// gives a clean one away: brush marks, patches that shine more than others, corners rubbed through, marks near the
// floor where feet and brooms go. scripts/world/finish.gd puts it on for Balanced and High.
uniform sampler2D diff_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform float depth = 1.0;               // of the normal map
uniform float rough = 1.0;
uniform float metal = 1.0;
uniform float patches = 0.05;            // how much the colour wanders
uniform float shine = 0.14;              // how much the gloss wanders
uniform float uneven = 0.0;              // how far from flat a hand left it: 1 is a few millimetres
uniform float brush = 0.0;               // depth of the marks of a brush, along the longer way
uniform float rubbed = 0.5;              // how far corners are worn
uniform vec4 under : source_color = vec4(0.62, 0.50, 0.36, 1.0); // what shows where they are
uniform float scuffs = 0.5;              // marks near the floor
varying vec3 place;
varying vec3 way;
varying float high;

void vertex() {
	place = VERTEX;
	way = NORMAL;
	UV *= uv_scale;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Height above whichever floor is under it: the cottage's two, or the annex's three.
	vec3 floors = at.x > 4.2 ? vec3(0.0, 3.0, 6.0) : vec3(0.6, 3.5, 99.0);
	float up = at.y - floors.x;
	up = at.y > floors.y - 0.05 ? at.y - floors.y : up;
	up = at.y > floors.z - 0.05 ? at.y - floors.z : up;
	high = up;
}

void fragment() {
	// The side it is seen from decides which way the marks lie on it.
	vec3 facing = abs(normalize(way));
	vec2 flat_ = facing.x > facing.y && facing.x > facing.z ? place.zy : (facing.y > facing.z ? place.xz : place.xy);
	float grain = max(length(fwidth(place)), 0.00001);      // metres to a pixel
	float broad = texture(noise_tex, flat_ * 0.31 + 0.17).r - 0.44;
	float mid = texture(noise_tex, flat_ * 1.7 + 0.61).r - 0.44;
	float fine = texture(noise_tex, flat_ * 7.0).r - 0.44;
	vec3 arm = texture(arm_tex, UV).rgb;
	vec3 colour = texture(diff_tex, UV).rgb * tint.rgb * COLOR.rgb;
	colour *= 1.0 + (broad * 1.3 + mid * 0.7) * patches * 2.0;
	float gloss = rough * arm.g + (broad * 0.9 + mid * 0.8 + fine * 0.3) * shine * 2.0;

	// Rounded corners turn faster than anything else does. Only while they are wide enough to see, or they glitter.
	float bend = length(fwidth(NORMAL)) / grain;
	float corner = smoothstep(45.0, 180.0, bend) * (1.0 - smoothstep(0.0015, 0.005, grain));
	float worn = corner * smoothstep(0.02, 0.22, mid * 0.8 + fine * 0.6 + rubbed * 0.24) * rubbed;
	colour = mix(colour, under.rgb * (0.8 + fine), worn);
	gloss = mix(gloss, 0.72, worn);

	// Feet, brooms and a wet mop.
	float low = (1.0 - smoothstep(0.02, 0.34, high)) * step(-0.05, high) * (1.0 - facing.y);
	float marks = smoothstep(0.06, 0.34, texture(noise_tex, flat_ * vec2(1.1, 3.4) + 0.3).r - 0.40 + low * 0.10) * low * scuffs;
	colour *= 1.0 - marks * vec3(0.26, 0.29, 0.33) - low * scuffs * 0.07;
	gloss += marks * 0.18;

	// Trowelled by hand: lamplight along it shows the hollows.
	if (uneven > 0.0) {
		float h = (broad * 0.013 + mid * 0.0034) * uneven;
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 a = cross(dy, NORMAL);
		vec3 b = cross(NORMAL, dx);
		float size = dot(dx, a);
		NORMAL = normalize(abs(size) * NORMAL - sign(size) * (dFdx(h) * a + dFdy(h) * b));
	}

	// The normal map, and over it the brush.
	NORMAL_MAP = texture(nor_tex, UV).rgb;
	NORMAL_MAP_DEPTH = depth;
	if (brush > 0.0) {
		float stroke = texture(noise_tex, flat_ * vec2(26.0, 1.3)).r * 0.7 + texture(noise_tex, flat_.yx * vec2(17.0, 0.9) + 0.5).r * 0.3;
		gloss += (stroke - 0.44) * 0.16;
		colour *= 1.0 + (stroke - 0.44) * brush;
	}
	vec3 turn = fwidth(NORMAL);
	gloss = clamp(gloss, 0.12, 0.97);
	ALBEDO = colour;
	ROUGHNESS = min(sqrt(gloss * gloss + min(dot(turn, turn), 0.5)), 0.98);
	METALLIC = metal * arm.b;
	AO = arm.r;
}
