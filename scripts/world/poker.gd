class_name Poker
extends Area3D
## Lets the player stir the fire.

@export var fireplace: Fireplace

func prompt() -> String:
	return "Stir the fire" if fireplace.can_stir() else ""

func interact(_player: Player) -> void:
	fireplace.stir()
