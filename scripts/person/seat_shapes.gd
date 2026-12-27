class_name SeatShapes
extends Resource
## What each seat in the world is really shaped like, measured from its mesh by tools/bake_seats.gd,
## so that she fits the cushions, leans on the actual back and finds the arms.
##
## Keyed by where the seat is. Lengths are from the seated eye point, along the way the seat faces.

## How far apart the heights in a profile are, and how far behind the eye they begin.
const STEP: float = 0.05
const FIRST: float = -0.30

## key -> {heights: PackedFloat32Array, back_low, back_high, arm_left, arm_right}
## soft: whether it gives, and deep: how far it can. An arm is (how far to her left, how high, how far forward it reaches).
@export var shapes: Dictionary = {}

static func key(at: Vector3) -> Vector3i:
	return Vector3i((at * 20.0).round())

func find(at: Vector3) -> Dictionary:
	var k: Vector3i = key(at)
	for x: int in [0, -1, 1]:
		for z: int in [0, -1, 1]:
			for y: int in [0, -1, 1]:
				var s: Dictionary = shapes.get(k + Vector3i(x, y, z), {})
				if not s.is_empty():
					return s
	return {}
