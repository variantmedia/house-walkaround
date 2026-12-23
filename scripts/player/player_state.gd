class_name PlayerState
extends Node
## One movement mode of the player. The player calls these hooks; a state asks
## for a change by calling player.change_state().

var player: Player

func enter(_previous: StringName) -> void:
	pass

func exit(_next: StringName) -> void:
	pass

func physics_update(_delta: float) -> void:
	pass

## Applies yaw and pitch from look input. Seated and slide states override it.
func apply_look(look: Vector2) -> void:
	player.rotate_y(-look.x)
	player.pitch = clampf(player.pitch - look.y, -1.5, 1.5)
