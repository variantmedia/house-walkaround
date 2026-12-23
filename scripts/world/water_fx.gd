class_name WaterFx
extends Node3D
## Splashes and ripple rings for whoever is in the pool.

@export var pool: WaterVolume
@export var surface: MeshInstance3D
@export var splash: GPUParticles3D
@export var splash_sound: AudioStreamPlayer3D
@export var stroke_sound: AudioStreamPlayer3D

var _ripples: PackedVector4Array = PackedVector4Array()
var _next: int = 0
var _player: Player
var _director: GraphicsDirector
var _travel: float = 0.0
var _last: Vector3 = Vector3.ZERO

func _ready() -> void:
	_ripples.resize(6)
	_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player != null:
		_player.splashed.connect(_on_splashed)
		_player.surfaced.connect(func() -> void: _on_splashed(0.2))

func _physics_process(_delta: float) -> void:
	if _player == null or _player.water != pool:
		return
	var at: Vector3 = _player.global_position
	_travel += Vector2(at.x - _last.x, at.z - _last.z).length()
	_last = at
	if _player.state_name() != &"Underwater" and _travel > 0.75:
		_travel = 0.0
		add_ripple(at, 0.35)
		if _player.state_name() == &"SurfaceSwimming":
			stroke_sound.global_position = at
			stroke_sound.pitch_scale = randf_range(0.85, 1.15)
			stroke_sound.play()

func add_ripple(at: Vector3, strength: float) -> void:
	if _director == null:
		_director = get_tree().get_first_node_in_group(&"graphics_director") as GraphicsDirector
		if _director == null:
			return
	_ripples[_next] = Vector4(at.x, at.z, _director.game_time(), strength)
	_next = (_next + 1) % _ripples.size()
	(surface.get_active_material(0) as ShaderMaterial).set_shader_parameter(&"ripples", _ripples)

func _on_splashed(strength: float) -> void:
	var at: Vector3 = _player.global_position
	at.y = pool.surface_y
	add_ripple(at, strength)
	splash.global_position = at
	splash.amount_ratio = clampf(strength, 0.15, 1.0)
	splash.restart()
	splash_sound.global_position = at
	splash_sound.volume_db = linear_to_db(clampf(strength, 0.15, 1.0))
	splash_sound.pitch_scale = randf_range(0.92, 1.08) * lerpf(1.25, 0.9, strength)
	splash_sound.play()
