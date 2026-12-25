class_name PlantFx
extends Node3D
## What moving plants sound like, and what falls from them: rustling as the
## player pushes through, the hush of nearby trees in each gust, petals from
## shaken roses and now and then a leaf from the old oaks.

const KINDS: Dictionary = {
	Greenery.Kind.GRASS: 0, Greenery.Kind.FLOWER: 0, Greenery.Kind.FERN: 1, Greenery.Kind.SHRUB: 1,
	Greenery.Kind.ROSE: 1, Greenery.Kind.CLIMBER: 1, Greenery.Kind.HOUSE: 2, Greenery.Kind.HANGING: 1,
}
const ROSE_PETALS: Array[Color] = [Color(0.80, 0.20, 0.26), Color(0.86, 0.34, 0.34), Color(0.74, 0.16, 0.22)]
const LEAVES: Array[Color] = [Color(0.22, 0.26, 0.08), Color(0.36, 0.27, 0.08), Color(0.42, 0.20, 0.06)]
const LAVENDER: Color = Color(0.30, 0.20, 0.52)
const CANOPY_HEARD: float = 26.0

@export var greenery: Greenery
@export var petals: GPUParticles3D
## Brushing through grass, through leaves, and against big soft ones.
@export var rustles: Array[AudioStreamPlayer3D] = []
@export var canopies: Array[AudioStreamPlayer3D] = []
@export var brush: AudioStreamPlayer3D

## Petals and leaves let go so far. Counted even without a GPU.
var shed: int = 0

var _loud: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
var _oaks: Array[Vector4] = []
var _trees: Array[Vector4] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _look_again: float = 0.0
## A shaken tree lets its leaves go over a second or two.
var _shaken: Vector4 = Vector4.ZERO
var _to_drop: float = 0.0
var _player: Player

func _ready() -> void:
	_rng.seed = 23
	_player = get_tree().get_first_node_in_group(&"player") as Player
	greenery.brushed.connect(_on_brushed)

func _process(delta: float) -> void:
	if _trees.is_empty():
		_find_trees()
	var at: Vector3 = _player.global_position if _player != null else Vector3.ZERO
	_rustle(at, delta)
	_canopy(delta)
	if Breeze.current != null:
		(petals.process_material as ShaderMaterial).set_shader_parameter(&"wind", Breeze.current.at(at))
	_drop_leaves(delta)

func _find_trees() -> void:
	for i: int in range(1, greenery.count):
		var kind: Greenery.Kind = greenery.kind_of(i)
		if kind == Greenery.Kind.TREE or kind == Greenery.Kind.FIR:
			var root: Vector3 = greenery.root_of(i)
			_trees.append(Vector4(root.x, root.y, root.z, greenery.height_of(i)))
			if kind == Greenery.Kind.TREE and root.length() < 26.0:
				_oaks.append(_trees[-1])

## Louder the faster the player moves and the more they are pushing through.
func _rustle(at: Vector3, delta: float) -> void:
	var want: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
	for i: int in greenery.touching:
		want[KINDS[greenery.kind_of(i)]] += 0.45
	for i: int in rustles.size():
		var aim: float = minf(want[i], 1.0) * clampf(greenery.pace / 2.4, 0.0, 1.3)
		_loud[i] = lerpf(_loud[i], aim, 1.0 - exp(-delta * (14.0 if aim > _loud[i] else 5.0)))
		var voice: AudioStreamPlayer3D = rustles[i]
		voice.global_position = at + Vector3.UP * 0.7
		voice.volume_db = linear_to_db(maxf(_loud[i], 0.0005)) - 5.0
		voice.pitch_scale = 0.9 + 0.2 * minf(greenery.pace / 4.0, 1.0)
		voice.stream_paused = _loud[i] < 0.004

## The nearest trees hush and sigh as each gust reaches them.
func _canopy(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	_look_again -= delta
	if _look_again <= 0.0:
		_look_again = 1.0
		var ear: Vector3 = camera.global_position
		_trees.sort_custom(func(a: Vector4, b: Vector4) -> bool: return Vector2(a.x - ear.x, a.z - ear.z).length_squared() < Vector2(b.x - ear.x, b.z - ear.z).length_squared())
		for i: int in mini(canopies.size(), _trees.size()):
			# Spread out, so they surround the listener instead of piling up.
			var t: Vector4 = _trees[i * 2 % _trees.size()]
			canopies[i].global_position = Vector3(t.x, t.y + t.w * 0.55, t.z)
	for voice: AudioStreamPlayer3D in canopies:
		var force: float = Breeze.current.at(voice.global_position).length() if Breeze.current != null else 0.3
		voice.volume_db = lerpf(voice.volume_db, linear_to_db(clampf(force * force * 0.85, 0.01, 1.2)) - 6.0, 1.0 - exp(-delta * 2.5))

func _on_brushed(plant: int, kind: Greenery.Kind, speed: float) -> void:
	var root: Vector3 = greenery.root_of(plant)
	var top: Vector3 = root + Vector3.UP * greenery.height_of(plant) * 0.7
	if kind == Greenery.Kind.TREE:
		_shaken = Vector4(root.x, root.y, root.z, greenery.height_of(plant))
		_to_drop = 16.0
		top = root + Vector3.UP * 2.5
	if kind != Greenery.Kind.GRASS and speed > 0.4:
		brush.global_position = top
		brush.volume_db = lerpf(-16.0, -4.0, clampf(speed / 4.0, 0.0, 1.0))
		brush.pitch_scale = _rng.randf_range(0.85, 1.15) * (0.8 if KINDS.get(kind, 2) == 2 else 1.0)
		brush.play()
	var wide: float = greenery.table[plant * Greenery.STRIDE + 8]
	if kind == Greenery.Kind.ROSE:
		_shed(top, wide, root.y, _rng.randi_range(1, 2 + int(speed)), ROSE_PETALS, 0.017)
	elif kind == Greenery.Kind.FLOWER and _rng.randf() < 0.5:
		_shed(top, wide * 0.6, root.y, _rng.randi_range(1, 3), [LAVENDER], 0.006)

func _drop_leaves(delta: float) -> void:
	if Breeze.current == null:
		return
	if _to_drop > 0.0:
		var before: int = ceili(_to_drop)
		_to_drop = maxf(_to_drop - delta * maxf(_to_drop * 1.6, 3.0), 0.0)
		for i: int in before - ceili(_to_drop):
			_drop_leaf(_shaken)
	for oak: Vector4 in _oaks:
		var force: float = Breeze.current.at(Vector3(oak.x, oak.y, oak.z)).length()
		if _rng.randf() < delta * 0.35 * force * force:
			_drop_leaf(oak)

func _drop_leaf(tree: Vector4) -> void:
	var turn: float = _rng.randf() * TAU
	var out: float = _rng.randf_range(0.5, 2.6)
	_shed(Vector3(tree.x + cos(turn) * out, tree.y + tree.w * _rng.randf_range(0.42, 0.62), tree.z + sin(turn) * out), 0.4, tree.y, 1, LEAVES, 0.035)

func _shed(from: Vector3, wide: float, ground: float, many: int, colours: Array[Color], size: float) -> void:
	shed += many
	if int(Settings.graphics.get("plants", 1)) == 0:
		return
	for i: int in many:
		var turn: float = _rng.randf() * TAU
		var way: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
		petals.emit_particle(Transform3D(Basis.IDENTITY, from + way * wide * _rng.randf()), way * 0.5 + Vector3.UP * _rng.randf_range(0.1, 0.6),
			colours[_rng.randi() % colours.size()] * _rng.randf_range(0.85, 1.15), Color(ground, size * _rng.randf_range(0.75, 1.2), _rng.randf(), 0.0),
			GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY | GPUParticles3D.EMIT_FLAG_COLOR | GPUParticles3D.EMIT_FLAG_CUSTOM)
