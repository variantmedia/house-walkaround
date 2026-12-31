class_name Waterslide
extends Path3D
## Rides and rendering share this node's curve: tools/pipeline builds the flume
## mesh from the same control points that are stored here.

@export var max_speed: float = 7.5
## Where on it a rider sits down, in metres from its start.
@export var sits_at: float = 0.75
## Inside radius of the flume, whose walls stand a little under half way round, higher on the outside of a bend.
@export var radius: float = 0.55
## Bank angle in radians, sampled evenly along the curve (positive leans right).
@export var banking: PackedFloat32Array = PackedFloat32Array()

func length() -> float:
	return curve.get_baked_length()

func rider_position(offset: float) -> Vector3:
	return to_global(curve.sample_baked(clampf(offset, 0.0, length()), true)) + Vector3.UP * 0.12

func direction_at(offset: float) -> Vector3:
	var l: float = length()
	var a: float = clampf(offset - 0.15, 0.0, l - 0.3)
	return (global_basis * (curve.sample_baked(a + 0.3, true) - curve.sample_baked(a, true))).normalized()

func bank_at(offset: float) -> float:
	if banking.size() < 2:
		return 0.0
	var t: float = clampf(offset / length(), 0.0, 1.0) * (banking.size() - 1)
	var i: int = mini(int(t), banking.size() - 2)
	return lerpf(banking[i], banking[i + 1], t - i)

## The top of its left wall (-1) or its right one (1).
func rim_at(offset: float, side: float) -> Vector3:
	var along: Vector3 = direction_at(offset)
	var bank: float = bank_at(offset)
	var level: Vector3 = along.cross(Vector3.UP).normalized()
	var right: Vector3 = level * cos(bank) + along.cross(level) * sin(bank)
	var up: Vector3 = right.cross(along)
	var open: float = 1.0 - 0.22 * (1.0 - smoothstep(0.0, 2.2, length() - offset))
	var angle: float = (1.46 * side + 0.42 * bank) * open
	return to_global(curve.sample_baked(clampf(offset, 0.0, length()), true)) + up * radius + (right * sin(angle) - up * cos(angle)) * radius
