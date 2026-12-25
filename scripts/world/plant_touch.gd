class_name PlantTouch
extends Area3D
## Lets the player run a hand through a houseplant.

@onready var _plant: HousePlant = get_parent()

func prompt() -> String:
	return "Set it swinging" if _plant.hanging else "Brush the leaves"

func interact(player: Player) -> void:
	_plant.touch(player.global_position)
