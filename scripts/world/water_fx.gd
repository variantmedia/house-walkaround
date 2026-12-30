class_name WaterFx
extends Node3D
## Everything the player does to the water: wakes, strokes, splashes and the
## drops that fall back afterwards.

@export var pool: WaterVolume
@export var tub: WaterVolume
@export var pool_sim: WaterSim
@export var tub_sim: WaterSim
@export var splash: GPUParticles3D
@export var splash_sound: AudioStreamPlayer3D
@export var stroke_sound: AudioStreamPlayer3D

## How deep the body presses into the surface, in metres.
const DRAFT: float = 0.075

## Her limbs, each from one joint to the next, and how thick it is where it cuts the surface.
const LIMBS: Array[Array] = [[&"forearm_l", &"hand_l", 0.040], [&"hand_l", &"middle3_l", 0.045], [&"forearm_r", &"hand_r", 0.040], [&"hand_r", &"middle3_r", 0.045],
	[&"thigh_l", &"calf_l", 0.085], [&"calf_l", &"foot_l", 0.060], [&"thigh_r", &"calf_r", 0.085], [&"calf_r", &"foot_r", 0.060]]

## Where each limb cut the surface a moment ago, or INF where it didn't.
var _cuts: PackedVector3Array = PackedVector3Array()
## Falling drops still to land: when, where, size and strength.
var _falling: Array[Dictionary] = []
var _player: Player
var _travel: float = 0.0
var _last: Vector3 = Vector3.ZERO
var _was_in: bool = false
var _clock: float = 0.0
## Whether each water is in view, not counting what the house hides.
var _seen: Dictionary[WaterVolume, VisibleOnScreenNotifier3D] = {}

func _ready() -> void:
	for water: WaterVolume in [pool, tub]:
		_seen[water] = _watch(water)
	_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player != null:
		_player.splashed.connect(_on_splashed)
		_player.surfaced.connect(func() -> void: _on_splashed(0.2))

## Feels for a water from a little above it down to its floor, where its light falls.
func _watch(water: WaterVolume) -> VisibleOnScreenNotifier3D:
	var box: AABB = AABB(Vector3(water.outline[0].x, -water.depth, water.outline[0].y), Vector3(0.0, water.depth + 0.3, 0.0))
	for p: Vector2 in water.outline:
		box = box.expand(Vector3(p.x, 0.0, p.y))
	var seen: VisibleOnScreenNotifier3D = VisibleOnScreenNotifier3D.new()
	seen.aabb = box.grow(0.4)
	water.add_child(seen)
	return seen

func _process(_delta: float) -> void:
	for water: WaterVolume in _seen:
		_sim_for(water).resting = not _seen[water].is_on_screen() and (_player == null or _player.water != water)

func _physics_process(delta: float) -> void:
	_clock += delta
	_land_drops()
	if _player == null:
		return
	_limbs(delta)
	var sim: WaterSim = _sim_for(_player.water)
	var at: Vector3 = _player.global_position
	if sim == null:
		_was_in = false
		return
	var moved: Vector2 = Vector2(at.x - _last.x, at.z - _last.z)
	if _was_in and moved.length() > 0.002 and moved.length() < 1.0:
		_wake(sim, at, moved, delta)
	elif _was_in and randf() < delta * 2.0:
		# Nobody floats perfectly still.
		sim.push(Vector2(at.x, at.z), 0.24, -0.006 * _nearness(at))
	_last = at
	_was_in = true

## Each arm and leg that goes through the surface parts the water for itself: a hand trailed through it draws a line,
## legs on the steps make rings, and a hand that comes down on it splashes.
func _limbs(delta: float) -> void:
	_cuts.resize(LIMBS.size())
	var her: Person = _player.person
	var frame: Transform3D = her.frame()
	var water: WaterVolume = null
	for w: WaterVolume in [pool, tub]:
		if absf(frame.origin.y - w.surface_y) < 2.2 and (w.contains(Vector3(frame.origin.x, w.surface_y - 0.01, frame.origin.z)) or _player.water == w):
			water = w
	if water == null:
		_cuts.fill(Vector3.INF)
		return
	var sim: WaterSim = _sim_for(water)
	for i: int in LIMBS.size():
		var from: Vector3 = frame * her.body.at(LIMBS[i][0])
		var to: Vector3 = frame * her.body.at(LIMBS[i][1])
		var was: Vector3 = _cuts[i]
		_cuts[i] = Vector3.INF
		if (from.y > water.surface_y) == (to.y > water.surface_y):
			continue
		var cut: Vector3 = from.lerp(to, (water.surface_y - from.y) / (to.y - from.y))
		if not water.contains(cut + Vector3.DOWN * 0.005):
			continue
		_cuts[i] = cut
		var wide: float = LIMBS[i][2]
		if not was.is_finite():
			# It has just gone in, or come out.
			sim.push(Vector2(cut.x, cut.z), wide * 1.6, -0.018, 0.0, 0.05)
			continue
		var moved: Vector3 = (cut - was) * Vector3(1.0, 0.0, 1.0)
		var speed: float = moved.length() / delta
		if speed < 0.04 or speed > 6.0:
			continue
		var deep: float = minf(speed, 1.4) * wide * 0.42
		sim.push(Vector2(cut.x, cut.z), wide, -deep)
		sim.push(Vector2(was.x, was.z), wide, deep, 0.0, clampf(speed - 0.6, 0.0, 1.5) * 0.05)

func _sim_for(water: WaterVolume) -> WaterSim:
	if water == null:
		return null
	return tub_sim if water == tub else pool_sim

## 1 at the surface, falling to 0 for a swimmer two metres down.
func _nearness(at: Vector3) -> float:
	if _player.state_name() != &"Underwater":
		return 1.0
	return clampf(1.0 - (_player.water.surface_y - at.y - 1.6) / 1.4, 0.0, 1.0) * 0.6

## The body pushes water aside in front and lets it fall in behind.
func _wake(sim: WaterSim, at: Vector3, moved: Vector2, delta: float) -> void:
	var near: float = _nearness(at)
	var here: Vector2 = Vector2(at.x, at.z)
	var before: Vector2 = here - moved
	var speed: float = moved.length() / delta
	var foam: float = clampf(speed - 0.7, 0.0, 1.5) * 0.035 * near
	sim.push(here, 0.24, -DRAFT * near)
	sim.push(before, 0.24, DRAFT * near, 0.0, foam)
	_travel += moved.length()
	if _travel < 0.75 or near < 0.9:
		return
	_travel = 0.0
	if _player.state_name() == &"SurfaceSwimming":
		var ahead: Vector2 = moved.normalized()
		for side: float in [-1.0, 1.0]:
			sim.push(here + ahead * 0.45 + ahead.orthogonal() * side * 0.38, 0.13, -0.045, 0.0, 0.35)
		stroke_sound.global_position = at
		stroke_sound.pitch_scale = randf_range(0.85, 1.15)
		stroke_sound.play()

func _on_splashed(strength: float) -> void:
	var water: WaterVolume = _player.water if _player.water != null else pool
	var at: Vector3 = _player.global_position
	at.y = water.surface_y
	splash_at(_sim_for(water), at, strength)
	splash.global_position = at
	splash.amount_ratio = clampf(strength, 0.12, 1.0)
	splash.restart()
	splash_sound.global_position = at
	splash_sound.volume_db = linear_to_db(clampf(strength, 0.15, 1.0))
	splash_sound.pitch_scale = randf_range(0.92, 1.08) * lerpf(1.25, 0.9, strength)
	splash_sound.play()

## A crater, the column that jumps back up out of it, then a patter of drops.
func splash_at(sim: WaterSim, at: Vector3, strength: float) -> void:
	var here: Vector2 = Vector2(at.x, at.z)
	sim.push(here, 0.34, -0.20 * strength, -0.9 * strength, 0.8 * strength)
	for i: int in int(5.0 + 5.0 * strength):
		var around: Vector2 = here + Vector2.from_angle(randf() * TAU) * randf_range(0.15, 0.55)
		sim.push(around, 0.16, 0.03 * strength, 0.0, 0.5 * strength)
	_falling.append({"at": here, "time": _clock + 0.28, "radius": 0.22, "height": 0.16 * strength, "foam": 0.5 * strength, "sim": sim})
	for i: int in int(50.0 * strength):
		var time: float = randf_range(0.35, 1.0)
		var spot: Vector2 = here + Vector2.from_angle(randf() * TAU) * randf_range(0.2, 1.9) * time * (0.5 + strength)
		_falling.append({"at": spot, "time": _clock + time, "radius": 0.05, "height": -randf_range(0.01, 0.035), "foam": 0.12, "sim": sim})

func _land_drops() -> void:
	for i: int in range(_falling.size() - 1, -1, -1):
		var d: Dictionary = _falling[i]
		if d["time"] <= _clock:
			(d["sim"] as WaterSim).push(d["at"], d["radius"], d["height"], 0.0, d["foam"])
			_falling.remove_at(i)
