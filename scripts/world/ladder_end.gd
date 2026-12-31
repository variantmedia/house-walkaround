class_name LadderEnd
extends Area3D
## The part of a ladder within reach from the ground, or from the floor at the top.

@export var top: bool = false

func prompt() -> String:
	return "Climb down" if top else "Climb the ladder"

func interact(player: Player) -> void:
	player.climb_ladder(get_parent() as Ladder)
