class_name Ambience
extends Node3D
## Occasional night birds and owls from the woods around the player.

@export var calls: Array[AudioStream] = []
@export var min_gap: float = 9.0
@export var max_gap: float = 26.0

var _wait: float = 6.0
@onready var _voice: AudioStreamPlayer3D = $Voice

func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or calls.is_empty():
		return
	_wait = randf_range(min_gap, max_gap)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var angle: float = randf_range(0.0, TAU)
	var reach: float = randf_range(18.0, 38.0)
	_voice.global_position = camera.global_position + Vector3(cos(angle) * reach, randf_range(3.0, 9.0), sin(angle) * reach)
	_voice.stream = calls.pick_random()
	_voice.pitch_scale = randf_range(0.92, 1.08)
	_voice.play()
