// Reads the fire simulation: heat, smoke, burning, firelight for each point in the hearth.
uniform sampler3D fire_tex : filter_linear, repeat_disable;
uniform sampler3D wood_tex : filter_linear, repeat_disable;
uniform sampler3D flow_tex : filter_linear, repeat_disable;
uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform mat4 fire_from_world = mat4(1.0);
uniform float fire_live = 0.0;

// Colour of something glowing at `t`, where 1 is about 1500 K.
vec3 incandescent(float t) {
	t = max(t, 0.0);
	return vec3(pow(t, 1.6), 0.27 * pow(t, 2.6), 0.012 * pow(t, 6.0));
}
vec3 fire_at(vec3 world) { return (fire_from_world * vec4(world, 1.0)).xyz; }
