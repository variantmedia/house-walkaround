// Shared by everything the person wears or is made of: how wet each part is, and
// fading out when the camera comes too close.
//
// UV2 is where a vertex was on the standing figure, so water can soak her to a height
// that stays put when she sits down. scripts/person/person_body.gd sets the rest.
instance uniform float soak_line = -1.0;  // metres up the standing figure the water has reached
instance uniform float soak = 0.0;        // 1 dripping, 0 dry
instance uniform float ghost = 0.0;       // 1 not drawn; 2 seen through her own eyes: only what is an arm's length off
global uniform float game_time;

#include "res://shaders/person/noise.gdshaderinc"

// How wet the cloth is here. Water creeps up a little past the line, unevenly, and dries in patches from the edge.
float wetness(vec2 rest) {
	if (soak < 0.004) {
		return 0.0;
	}
	float n = mottle(rest * 22.0) * 0.65 + mottle(rest * 61.0) * 0.35;
	float below = smoothstep(0.035, -0.035, rest.y - soak_line + (n - 0.5) * 0.09);
	return below * smoothstep(0.0, 0.35, soak * 1.35 - n * 0.35);
}

// An ordered pattern of holes: cheaper than blending, and hair stays in the right order.
bool faded_at(vec2 pixel, float far) {
	if (ghost < 0.004) {
		return false;
	}
	if (ghost > 1.5) {
		return far < 0.25;
	}
	float d = fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
	return d < ghost;
}
#define faded(pixel) faded_at(pixel, length(VERTEX))
