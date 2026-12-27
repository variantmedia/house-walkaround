class_name ThingSpots
extends Resource
## What stands within reach of each seat and exactly where, found by tools/bake_things.gd in the finished rooms.

## {"seat": its key, see SeatShapes, "model": in models/things, "at": Transform3D in the world, "hand": 0 left or 1 right,
## "under": Transform3D of the books a book lies on, "over": height of what is between it and her}
@export var spots: Array[Dictionary] = []

func at_seat(eye: Vector3) -> Dictionary:
	var k: Vector3i = SeatShapes.key(eye)
	for s: Dictionary in spots:
		var by: Vector3i = (s["seat"] as Vector3i) - k
		if maxi(absi(by.x), maxi(absi(by.y), absi(by.z))) <= 1:
			return s
	return {}
