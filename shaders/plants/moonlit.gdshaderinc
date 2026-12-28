// How a fir takes light on Balanced and High. Needles are round and thin, so light wraps round a spray and comes through it,
// and a low moon behind a tree draws a silver line along whatever it can reach: tips, not the shaded heart.
// Needs a varying float v_thin: 1 at the tips, 0 in the middle of the tree.
uniform float through = 1.6;  // light that comes through the needles
uniform float silver = 0.6;   // the sheen of needles seen against the moon
uniform vec3 sky_light : source_color = vec3(0.50, 0.55, 0.68); // what the open sky gives a tree's dark side
uniform float sky_amount = 0.3;

// Colour goes first in moonlight: the eye sees needles by it as grey more than green.
uniform float greyed = 0.3;

vec3 by_moon(vec3 c) {
	return mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))), greyed);
}

// Which of two looks a pixel takes: the same pattern for both, so that together they always cover.
float sieve(vec2 at) {
	return fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715))));
}

// 0 while a tree is near, 1 once its painted stand-in has taken over.
float gone(vec3 root, vec3 eye, vec2 swap) {
	return smoothstep(swap.x, swap.y, distance(root.xz, eye.xz));
}
