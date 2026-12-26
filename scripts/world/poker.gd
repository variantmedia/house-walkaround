class_name Poker
extends Area3D
## Lets the player stir the fire.

@export var fireplace: Fireplace

func prompt() -> String:
	return "Stir the fire" if fireplace.can_stir() else ""

func touch_kind() -> StringName:
	return &"poke"

func touch_time() -> float:
	return 1.25

func touch_point(_from: Vector3) -> Vector3:
	return fireplace.to_global(fireplace.light_home + Vector3(0.0, 0.16, 0.0))

func interact(_player: Player) -> void:
	fireplace.stir()
