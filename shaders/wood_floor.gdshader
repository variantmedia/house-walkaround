shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Oak boards from the atlas made by tools/pipeline/boards.py. Each board is a real
// one, tinted by its vertex colour (x1.6). Finish and wear come from where people walk.
uniform sampler2D diff_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear_tex : filter_linear, repeat_disable;     // r ground, g attic, b treads
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 wear_rect;            // x0, z0, 1 / width, 1 / depth
uniform vec2 storeys = vec2(0.63, 3.45);
uniform vec3 tint : source_color = vec3(1.0);
uniform float gloss = 0.40;
varying vec3 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec3 mask = texture(wear_tex, (place.xz - wear_rect.xy) * wear_rect.zw).rgb;
	float wear = place.y < storeys.x ? mask.r : (place.y > storeys.y ? mask.g : mask.b);
	float broad = texture(noise_tex, place.xz * 0.23).r;
	float fine = texture(noise_tex, place.xz * vec2(1.9, 1.3) + 0.4).r;
	vec3 arm = texture(arm_tex, UV).rgb;
	vec3 own = COLOR.rgb * 1.6;
	vec3 wood = texture(diff_tex, UV).rgb * own * tint;
	// Feet take the stain and the shine off, and leave the grain a little pale and dry
	wear = clamp(wear * (0.55 + fine * 0.9), 0.0, 1.0);
	float grey = dot(wood, vec3(0.30, 0.55, 0.15));
	wood = mix(wood, mix(vec3(grey), wood, 0.80) * 1.22, wear * 0.75);
	ALBEDO = wood * (0.93 + broad * 0.14);
	// Every board has taken the oil differently
	float board = fract(own.r * 37.0 + own.b * 71.0) - 0.5;
	ROUGHNESS = clamp(gloss + (arm.g - 0.45) * 0.55 + (broad - 0.5) * 0.20 + board * 0.10 + wear * 0.17, 0.16, 0.95);
	// Rounded nosings are thinner than a pixel from a few steps away: soften them there, or they glitter
	vec3 bend = fwidth(NORMAL);
	ROUGHNESS = min(sqrt(ROUGHNESS * ROUGHNESS + min(dot(bend, bend), 0.7)), 0.97);
	SPECULAR = 0.45;
	AO = mix(1.0, arm.r, 0.9);
	AO_LIGHT_AFFECT = 0.35;
	NORMAL_MAP = texture(nor_tex, UV).rgb;
	NORMAL_MAP_DEPTH = mix(0.9, 0.6, wear);
}
