class_name Seat
extends Area3D
## Something to sit on. The node's -Z is the direction the sitter faces and its
## origin is the seated eye point.

@export var label: String = "Sit"
@export var look_limit: float = 2.2
## Optional standing spot, relative to this node, used when getting up.
@export var exit_offset: Vector3 = Vector3.ZERO

func prompt() -> String:
	return label

func interact(player: Player) -> void:
	player.sit(self)

func eye_position() -> Vector3:
	return global_position

func facing_yaw() -> float:
	return global_rotation.y

func exit_position(arrived_from: Vector3) -> Vector3:
	return arrived_from if exit_offset == Vector3.ZERO else global_transform * exit_offset
