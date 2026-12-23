class_name Door
extends AnimatableBody3D
## A hinged door. The origin is on the hinge line.

signal moved(open: bool)

@export var open_angle: float = 1.65
@export var is_open: bool = false

var _tween: Tween
var _closed_yaw: float = 0.0

@onready var _sound: AudioStreamPlayer3D = get_node_or_null(^"Sound")

func _ready() -> void:
	add_to_group(&"doors")
	_closed_yaw = rotation.y
	if is_open:
		rotation.y += open_angle

func prompt() -> String:
	return "Close door" if is_open else "Open door"

func interact(_player: Player) -> void:
	is_open = not is_open
	moved.emit(is_open)
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(self, ^"rotation:y", _closed_yaw + (open_angle if is_open else 0.0), 0.9) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if _sound != null:
		_sound.play()
