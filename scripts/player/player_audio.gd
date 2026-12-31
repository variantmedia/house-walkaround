extends Node3D
## Footsteps by surface, landing thumps, the brush of cloth as she moves, slide rush and the underwater bed. And the
## sound of the room she is in.

## How much a room gives back, and how big it sounds. In the order of the zones in LightZones: the cottage's ground
## floor (stone, rugs), the attic under the thatch, the library, the game room and the loft over it.
const ROOMS: Array[Vector2] = [Vector2(0.11, 0.34), Vector2(0.05, 0.26), Vector2(0.09, 0.42), Vector2(0.10, 0.44), Vector2(0.06, 0.30)]

const SURFACES: Dictionary = {&"stone": "stone", &"tile": "stone", &"wood": "wood", &"grass": "grass", &"leaves": "grass", &"water": "water", &"soil": "grass"}

var _streams: Dictionary = {}
var _cloth: AudioStreamPlayer3D
var _rugs: Array[AABB] = []
var _zones: LightZones
var _room: Vector2 = Vector2(0.0, 0.3)
var _look: float = 0.0
@onready var _player: Player = get_parent()
@onready var _step: AudioStreamPlayer3D = $Step
@onready var _under: AudioStreamPlayer = $Underwater
@onready var _slide: AudioStreamPlayer = $Slide

func _ready() -> void:
	for kind: String in ["stone", "wood", "grass", "water"]:
		var r: AudioStreamRandomizer = AudioStreamRandomizer.new()
		r.random_pitch = 1.12
		r.random_volume_offset_db = 2.5
		for i: int in 4:
			r.add_stream(-1, load("res://audio/step_%s_%d.wav" % [kind, i]))
		_streams[kind] = r
	_cloth = AudioStreamPlayer3D.new()
	_cloth.stream = load("res://audio/rustle_soft.wav")
	_cloth.bus = &"Effects"
	_cloth.volume_db = -80.0
	_cloth.pitch_scale = 1.35
	add_child(_cloth)
	_find_rooms.call_deferred()
	_player.stepped.connect(_on_step)
	_player.landed.connect(_on_landed)
	_player.submerged_changed.connect(_on_submerged)
	_player.slide_started.connect(func() -> void: _slide.play())
	_player.slide_ended.connect(func() -> void: _slide.stop())

func _find_rooms() -> void:
	var world: Node = _player.get_parent()
	_zones = world.find_children("*", "LightZones", true, false).pop_front() as LightZones
	for n: Node in world.find_children("rug_*", "Node3D", true, false):
		for m: Node in n.find_children("*", "MeshInstance3D", true, false):
			_rugs.append((m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb())

## A rug takes the knock out of a step.
func _on_rug() -> bool:
	var at: Vector3 = _player.global_position
	for r: AABB in _rugs:
		if absf(at.y - r.end.y) < 0.12 and r.grow(0.02).has_point(Vector3(at.x, r.get_center().y, at.z)):
			return true
	return false

func _process(delta: float) -> void:
	_sound_the_room(delta)
	var brushing: float = 0.0
	if Settings.footsteps and _player.is_grounded_state():
		brushing = clampf(Vector2(_player.velocity.x, _player.velocity.z).length() / 4.5, 0.0, 1.0)
	_cloth.volume_db = lerpf(_cloth.volume_db, linear_to_db(maxf(brushing * 0.07, 0.0001)), 1.0 - exp(-6.0 * delta))
	if (brushing > 0.02) != _cloth.playing and (brushing > 0.02 or _cloth.volume_db < -70.0):
		_cloth.playing = brushing > 0.02
	if _slide.playing:
		var pace: float = clampf(_player.velocity.length() / 7.0, 0.2, 1.0)
		_slide.volume_db = linear_to_db(pace * 0.8)
		_slide.pitch_scale = lerpf(0.8, 1.25, pace)

## A few times a second: how much of what is heard comes back off the walls about her. None outdoors or on a phone.
func _sound_the_room(delta: float) -> void:
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.15
	var want: Vector2 = Vector2(0.0, _room.y)
	if _zones != null and Settings.preset != Settings.Preset.MOBILE:
		for i: int in mini(_zones.zones.size(), ROOMS.size()):
			if _zones.zones[i].has_point(_player.global_position + Vector3.UP):
				want = ROOMS[i]
	_room = _room.lerp(want, 0.25)
	var bus: int = AudioServer.get_bus_index(&"Effects")
	if bus < 0 or AudioServer.get_bus_effect_count(bus) == 0:
		return
	var echo: AudioEffectReverb = AudioServer.get_bus_effect(bus, 0) as AudioEffectReverb
	AudioServer.set_bus_effect_enabled(bus, 0, _room.x > 0.004)
	echo.wet = _room.x
	echo.room_size = _room.y

## A walk is quiet, a jog lands a little harder and a run harder still.
func _on_step(surface: StringName, _running: bool) -> void:
	var pace: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	_play(surface, remap(clampf(pace, _player.walk_speed, _player.run_speed), _player.walk_speed, _player.run_speed, -10.0, -4.0))

func _on_landed(speed: float) -> void:
	if speed > 1.5:
		_play(_player.surface_below(), lerpf(-10.0, 0.0, clampf(speed / 7.0, 0.0, 1.0)))

func _play(surface: StringName, volume: float) -> void:
	if not Settings.footsteps:
		return
	_step.stream = _streams[SURFACES.get(surface, "stone")]
	var soft: bool = surface != &"water" and _on_rug()
	_step.volume_db = volume - (7.0 if soft else 0.0)
	# Stair treads are hollow underneath.
	_step.pitch_scale = 0.72 if soft else 0.86 if surface == &"wood" and _player.person != null and _player.person.on_stairs() > 0.5 else 1.0
	_step.play()

func _on_submerged(under: bool) -> void:
	if under:
		_under.play()
	else:
		_under.stop()
