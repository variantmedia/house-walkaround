class_name Lamp
extends Area3D
## A switchable lamp: toggles its light and the glow of its shade.

@export var light_path: NodePath
@export var shade_path: NodePath
@export var shade_surface: int = 0
@export var lit: bool = true

@onready var _light: Light3D = get_node_or_null(light_path)
@onready var _shade: MeshInstance3D = get_node_or_null(shade_path)
@onready var _sound: AudioStreamPlayer3D = get_node_or_null(^"Sound")

func _ready() -> void:
	_apply()

func prompt() -> String:
	return "Switch off" if lit else "Switch on"

func interact(_player: Player) -> void:
	lit = not lit
	_apply()
	if _sound != null:
		_sound.play()

func _apply() -> void:
	if _light != null:
		_light.visible = lit
	if _shade != null:
		var mat: BaseMaterial3D = _shade.get_active_material(shade_surface) as BaseMaterial3D
		if mat != null:
			var own: BaseMaterial3D = mat.duplicate()
			own.emission_enabled = lit
			_shade.set_surface_override_material(shade_surface, own)
