class_name Lamp
extends Area3D
## A switchable lamp: toggles its light and the glow of its shade.

@export var light_path: NodePath
@export var shade_path: NodePath
@export var lit: bool = true

@onready var _light: Light3D = get_node_or_null(light_path)
@onready var _shade: MeshInstance3D = get_node_or_null(shade_path)
@onready var _sound: AudioStreamPlayer3D = get_node_or_null(^"Sound")

func _ready() -> void:
	_apply()

func prompt() -> String:
	return "Switch off" if lit else "Switch on"

func touch_kind() -> StringName:
	return &"switch"

## Its pull. The switch is part of the lamp it belongs to.
func hold(from: Vector3) -> Dictionary:
	return Contacts.hold_on(get_parent() as Node3D, from)

func touch_point(from: Vector3) -> Vector3:
	var pull: Dictionary = hold(from)
	if not pull.is_empty():
		return Contacts.middle_of(pull)
	return global_position + Vector3.DOWN * 0.08

func interact(_player: Player) -> void:
	lit = not lit
	_apply()
	if _sound != null:
		_sound.play()

## On or off without a sound.
func put(on: bool) -> void:
	lit = on
	_apply()

func _apply() -> void:
	if _light != null:
		_light.visible = lit
	if _shade != null:
		_shade.set_instance_shader_parameter(&"lit", 1.0 if lit else 0.0)
