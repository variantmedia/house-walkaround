class_name PlantTouch
extends Area3D
## Lets the player run a hand through a houseplant.

@onready var _plant: HousePlant = get_parent()

func prompt() -> String:
	return "Set it swinging" if _plant.hanging else "Brush the leaves"

func touch_kind() -> StringName:
	return &"leaves"

func touch_time() -> float:
	return 0.9

## The near side of the leaves, upper half.
func touch_point(from: Vector3) -> Vector3:
	var toward: Vector3 = Vector3(from.x - global_position.x, 0.0, from.z - global_position.z).normalized()
	return global_position + toward * _plant.spread * 0.45 + Vector3.UP * (_plant.reach() * (0.12 if not _plant.hanging else -0.10))

func interact(player: Player) -> void:
	_plant.touch(player.global_position)
