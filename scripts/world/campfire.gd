class_name Campfire
extends Node3D
## The outdoor fire pit: wind makes the flames lean and surge, and the light follows them.

@export var flames: MeshInstance3D
@export var light: OmniLight3D
@export var crackle: AudioStreamPlayer3D
@export var crackle_sounds: Array[AudioStream] = []

var _noise: FastNoiseLite = FastNoiseLite.new()
var _time: float = 0.0
var _base_energy: float = 0.0
var _base_position: Vector3 = Vector3.ZERO
var _next_crackle: float = 0.5
var _material: ShaderMaterial

func _ready() -> void:
	_noise.frequency = 0.35
	_base_energy = light.light_energy
	_base_position = light.position
	_material = flames.get_active_material(0) as ShaderMaterial

func _process(delta: float) -> void:
	_time += delta
	var gust: float = _noise.get_noise_1d(_time * 1.3)
	var lean: Vector2 = Vector2(_noise.get_noise_1d(_time * 0.9 + 400.0), _noise.get_noise_1d(_time * 0.9 + 900.0)) * 0.55
	var surge: float = 1.0 + gust * 0.45
	_material.set_shader_parameter(&"surge", surge)
	_material.set_shader_parameter(&"lean", lean)
	light.light_energy = _base_energy * (surge + 0.22 * _noise.get_noise_1d(_time * 14.0))
	light.position = _base_position + Vector3(lean.x, gust * 0.25, lean.y) * 0.22
	_next_crackle -= delta
	if _next_crackle <= 0.0 and not crackle_sounds.is_empty():
		_next_crackle = randf_range(0.12, 1.1)
		crackle.stream = crackle_sounds.pick_random()
		crackle.pitch_scale = randf_range(0.85, 1.2)
		crackle.play()
