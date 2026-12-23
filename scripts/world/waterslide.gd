class_name Waterslide
extends Path3D
## Rides and rendering share this node's curve: tools/pipeline builds the flume
## mesh from the same control points that are stored here.

@export var max_speed: float = 7.5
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
