class_name Fireplace
extends Node3D
## Runs the great fire around the simulation: the chimney's changing draw, air
## spiralling into the gaps between logs, pressure building under the bark until
## it pops, sparks, sound and the light it throws into the room.

const SITES: int = 64
const WHIRLS: int = 6

@export var sim: FireSim
@export var flames: MeshInstance3D
@export var sparks: GPUParticles3D
@export var burst_sparks: GPUParticles3D
@export var ash: GPUParticles3D
@export var light: OmniLight3D
@export var low_light: OmniLight3D
@export var roar: AudioStreamPlayer3D
@export var pops: AudioStreamPlayer3D
@export var crackles: AudioStreamPlayer3D
@export var hiss: AudioStreamPlayer3D
@export var view_check: VisibleOnScreenNotifier3D
@export var pop_sounds: Array[AudioStream] = []
@export var crackle_sounds: Array[AudioStream] = []
@export_group("Shape")
## Which way most visible vents in the bark face.
@export var vent_lean: Vector3 = Vector3(-0.55, 0.65, 0.0)
@export var spark_floor: float = 0.055
@export var inlet: Vector3 = Vector3(-0.10, 0.08, 0.0)
@export var inlet_across: Vector3 = Vector3(0.0, 0.0, 0.7)
@export var light_home: Vector3 = Vector3(-0.10, 0.0, 0.0)
@export var light_heights: Vector2 = Vector2(0.45, 1.1)
## How much wood is burning at once; 1 fills the hearth with flame.
@export var fullness: float = 0.8
@export var middle: Vector3 = Vector3(0.4, 0.8, 0.0)

## Counted for tests and tuning.
var pops_heard: int = 0
var crackles_heard: int = 0
## Smoothed output, where 1 is this fire's usual blaze.
var blaze: float = 1.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _noise: FastNoiseLite = FastNoiseLite.new()
var _time: float = 0.0
var _vent: PackedVector3Array = PackedVector3Array()
var _out: PackedVector3Array = PackedVector3Array()
var _pressure: PackedFloat32Array = PackedFloat32Array()
var _strength: PackedFloat32Array = PackedFloat32Array()
var _heat: PackedFloat32Array = PackedFloat32Array()
var _seams: Array[Vector3] = []
var _seam_ways: Array[Vector3] = []
var _whirls: Array[Dictionary] = []
var _jets: Array[Dictionary] = []
var _gust: float = 0.0
## The air she drags past, in m/s, level.
var passing: Vector2 = Vector2.ZERO
var _her: Player
var _stirred: float = 0.0
var _flash: float = 0.0
var _usual: float = 0.0
var _base: float = 0.0
var _low_base: float = 0.0
var _height: float = 0.7
var _across: float = 0.0
var _detail: int = -1
var _voices: Dictionary = {}
var _level: Dictionary = {}

func _ready() -> void:
	_rng.seed = 41
	_noise.frequency = 1.0
	_time = 10.0
	_base = light.light_energy
	_low_base = low_light.light_energy
	for pair: Array in [[pops, 6], [crackles, 8], [hiss, 2]]:
		_level[pair[0]] = (pair[0] as AudioStreamPlayer3D).volume_db
		_make_voices(pair[0], pair[1])
	_find_seams()
	_choose_sites()
	sim.measured.connect(_on_measured)
	Settings.changed.connect(_match_settings)
	_match_settings()
	_wire_sparks()
	for door: Node in get_tree().get_nodes_in_group(&"doors"):
		(door as Door).moved.connect(func(_open: bool) -> void: _gust = 1.0)

func _match_settings() -> void:
	_detail = clampi(Settings.graphics.get("fire", 2), 0, 3)
	(flames.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter(&"fire_quality", float(_detail))
	var share: float = [0.35, 0.6, 0.85, 1.0][_detail]
	sparks.amount_ratio = share
	ash.amount_ratio = share

func _wire_sparks() -> void:
	var ends: PackedVector4Array = PackedVector4Array()
	for l: Vector4 in sim.logs:
		var at: Vector3 = global_transform * Vector3(l.x, l.y, l.z)
		ends.append(Vector4(at.x, at.y, at.z, l.w))
	for p: GPUParticles3D in [sparks, burst_sparks, ash]:
		var m: ShaderMaterial = p.process_material as ShaderMaterial
		m.set_shader_parameter(&"lines", ends)
		m.set_shader_parameter(&"line_count", ends.size())
		m.set_shader_parameter(&"floor_y", (global_transform * Vector3(0, spark_floor, 0)).y)
		m.set_shader_parameter(&"inlet", global_transform * inlet)
		m.set_shader_parameter(&"inlet_across", global_transform.basis * inlet_across)
		m.set_shader_parameter(&"flow_dir", global_transform.basis)

func _log_count() -> int:
	@warning_ignore("integer_division")
	return sim.logs.size() / 2

func _end(i: int) -> Vector3:
	var l: Vector4 = sim.logs[i]
	return Vector3(l.x, l.y, l.z)

## A seam is wherever two logs lie close enough to draw air between them.
func _find_seams() -> void:
	for i: int in _log_count():
		for j: int in range(i + 1, _log_count()):
			var a: Vector3 = _end(i * 2)
			var b: Vector3 = _end(i * 2 + 1)
			for k: int in 5:
				var from: Vector3 = a.lerp(b, 0.15 + 0.175 * k)
				var to: Vector3 = Geometry3D.get_closest_point_to_segment(from, _end(j * 2), _end(j * 2 + 1))
				if from.distance_to(to) - sim.logs[i * 2].w - sim.logs[j * 2].w < 0.07:
					_seams.append((from + to) * 0.5)
					_seam_ways.append((b - a).normalized())

func _choose_sites() -> void:
	var spots: PackedVector4Array = PackedVector4Array()
	for i: int in SITES:
		var n: int = _rng.randi() % _log_count()
		var t: float = _rng.randf_range(0.12, 0.88)
		var a: Vector3 = _end(n * 2)
		var b: Vector3 = _end(n * 2 + 1)
		var way: Vector3 = (b - a).normalized()
		# Most vents we can see: upwards and towards the room
		var out: Vector3 = vent_lean + Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 0.6
		out = (out - way * out.dot(way)).normalized()
		var r: float = lerpf(sim.logs[n * 2].w, sim.logs[n * 2 + 1].w, t)
		var at: Vector3 = a.lerp(b, t)
		spots.append(Vector4(at.x + out.x * r * 0.85, at.y + out.y * r * 0.85, at.z + out.z * r * 0.85, 0.0))
		_vent.append(at + out * r * 1.1)
		_out.append(out)
		_strength.append(_new_strength())
		_pressure.append(_strength[i] * _rng.randf())
		_heat.append(0.6)
	sim.sites = spots

## Seconds of steady heat a patch of bark holds before it gives. Few are strong.
func _new_strength() -> float:
	var r: float = _rng.randf()
	return 8.0 + 8.0 * r + 44.0 * pow(r, 18.0)

func stir() -> void:
	if _stirred > 0.6:
		return
	_stirred = 1.0
	_gust = maxf(_gust, 0.8)
	for i: int in 6:
		_pop(_rng.randi() % SITES, _rng.randf_range(0.4, 0.9))

func can_stir() -> bool:
	return _stirred < 0.6

func _process(delta: float) -> void:
	_time += delta
	var camera: Camera3D = get_viewport().get_camera_3d()
	var away: float = camera.global_position.distance_to(global_position) if camera != null else 0.0
	_watch(away)
	var near: bool = away < 9.0
	light.shadow_enabled = near and Settings.graphics["lamp_shadows"] > 0
	for p: GPUParticles3D in [sparks, ash, burst_sparks]:
		p.visible = away < 14.0
	if camera != null and near:
		var eye: Vector3 = (camera.global_position - to_global(middle)).normalized()
		for p: GPUParticles3D in [sparks, burst_sparks]:
			(p.process_material as ShaderMaterial).set_shader_parameter(&"eye_way", eye)

	# The wind across the chimney is never steady: lulls let smoke gather, gusts fan everything
	_gust = move_toward(_gust, 0.0, delta * 0.45)
	_stirred = move_toward(_stirred, 0.0, delta * 0.22)
	var wind: float = _gustiness()
	_feel_her(delta)
	sim.draft = clampf(1.0 + 0.75 * wind + 0.9 * _gust + 0.5 * passing.length(), 0.35, 2.4)
	sim.heartiness = fullness * clampf(1.0 + 0.85 * _noise.get_noise_1d(_time * 0.31 + 300.0) + 0.7 * _stirred, 0.45, 2.2)

	_weather(delta, wind)
	_spin_air(delta)
	_build_pressure(delta)
	_run_jets(delta)
	_glow(delta)

## Whoever walks by takes some of the air along, and the flames go with it for a moment.
func _feel_her(delta: float) -> void:
	if _her == null:
		_her = get_tree().get_first_node_in_group(&"player") as Player
		if _her == null:
			return
	var off: Vector3 = _her.global_position - global_position
	var near: float = exp(-Vector2(off.x, off.z).length_squared() / 1.7) if absf(off.y) < 1.5 else 0.0
	var pulled: Vector2 = Vector2(_her.velocity.x, _her.velocity.z).limit_length(3.0) * near
	passing = passing.lerp(pulled, 1.0 - exp(-delta * (6.0 if pulled.length() > passing.length() else 1.8)))

## How hard to work, given how far away the player is.
func _watch(away: float) -> void:
	sim.running = away < 4.0 or (away < 26.0 and view_check.is_on_screen())
	sim.lazy = away > 13.0

## About -1 to 1.
func _gustiness() -> float:
	return _noise.get_noise_1d(_time * 0.23) + 0.5 * _noise.get_noise_1d(_time * 0.9 + 80.0)

## For fires that stand in the wind.
func _weather(_delta: float, _wind: float) -> void:
	pass

func _spin_air(delta: float) -> void:
	while _whirls.size() < WHIRLS and not _seams.is_empty():
		var i: int = _rng.randi() % _seams.size()
		_whirls.append({"at": _seams[i], "way": _seam_ways[i] * (1.0 if _rng.randf() < 0.5 else -1.0), "age": 0.0,
			"life": _rng.randf_range(0.5, 2.2), "power": _rng.randf_range(14.0, 34.0), "lean": Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 0.35})
	for w: Dictionary in _whirls:
		w["age"] += delta
		w["at"] += (w["way"] as Vector3) * delta * 0.09
		var envelope: float = sin(PI * clampf(w["age"] / w["life"], 0.0, 1.0))
		sim.whirl(w["at"], 0.075, ((w["way"] as Vector3) + (w["lean"] as Vector3)).normalized() * w["power"] * envelope * sim.draft + Vector3(0, 0.001, 0), 4.0 * envelope, 1.6 * envelope)
	_whirls = _whirls.filter(func(w: Dictionary) -> bool: return w["age"] < w["life"])

func _build_pressure(delta: float) -> void:
	for i: int in SITES:
		_pressure[i] += delta * smoothstep(0.15, 0.45, _heat[i]) * (1.0 + 1.5 * _stirred)
		if _pressure[i] > _strength[i]:
			_pop(i, clampf(remap(_strength[i], 8.0, 60.0, 0.04, 1.0), 0.05, 1.0))

func _pop(i: int, force: float) -> void:
	_pressure[i] = 0.0
	_strength[i] = _new_strength()
	var out: Vector3 = _out[i]
	sim.burst(_vent[i], 0.045 + 0.04 * force, out * (1.2 + 6.0 * force), 0.25 + 1.3 * force, 0.15 + 0.35 * force)
	_flash = maxf(_flash, force * 0.55)
	var count: int = int(2.0 + 46.0 * force * force)
	if burst_sparks.is_visible_in_tree():
		for j: int in count:
			var way: Vector3 = (out + Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 0.42).normalized()
			var speed: float = _rng.randf_range(0.8, 2.2 + 3.2 * force)
			burst_sparks.emit_particle(Transform3D(Basis.IDENTITY, to_global(_vent[i])), global_transform.basis * way * speed, Color.WHITE, Color.WHITE,
				GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY)
	if force > 0.3:
		pops_heard += 1
		_play(pops, pop_sounds, _vent[i], linear_to_db(0.35 + 0.65 * force), 1.18 - 0.34 * force)
		# The crack it leaves keeps venting: a little torch, sometimes a hiss
		_jets.append({"at": _vent[i], "way": out, "left": _rng.randf_range(0.5, 2.4) * (0.5 + force), "force": force})
		if _rng.randf() < 0.4:
			_play(hiss, [hiss.stream], _vent[i], 0.0, _rng.randf_range(0.85, 1.2))
	else:
		crackles_heard += 1
		_play(crackles, crackle_sounds, _vent[i], linear_to_db(0.25 + force * 1.6), _rng.randf_range(0.85, 1.25))

## Each sound gets a player of its own, so one pop never cuts off or moves another.
func _make_voices(template: AudioStreamPlayer3D, count: int) -> void:
	var group: Array[AudioStreamPlayer3D] = [template]
	for i: int in count - 1:
		var copy: AudioStreamPlayer3D = template.duplicate() as AudioStreamPlayer3D
		add_child(copy)
		group.append(copy)
	_voices[template] = group

func _play(template: AudioStreamPlayer3D, choices: Array, at: Vector3, db: float, pitch: float) -> void:
	if choices.is_empty() or not is_inside_tree():
		return
	var group: Array[AudioStreamPlayer3D] = _voices[template]
	var player: AudioStreamPlayer3D = group.pop_front()
	group.append(player)
	player.position = at
	player.stream = choices[_rng.randi() % choices.size()]
	player.volume_db = db + _level[template]
	player.pitch_scale = pitch * _rng.randf_range(0.93, 1.07)
	player.play()

func _run_jets(delta: float) -> void:
	for j: Dictionary in _jets:
		j["left"] -= delta
		var sputter: float = 0.4 + 0.6 * absf(sin(_time * 31.0 + (j["at"] as Vector3).z * 50.0))
		sim.burst(j["at"], 0.035, (j["way"] as Vector3) * 0.55 * j["force"] * sputter, 0.10 * j["force"] * sputter, 0.03)
	_jets = _jets.filter(func(j: Dictionary) -> bool: return j["left"] > 0.0)

func _on_measured(heat: float, height: float, across: float, sites: PackedVector2Array) -> void:
	@warning_ignore("integer_division")
	if sim.steps_run > sim.prewarm_steps / 2:
		_usual = heat if _usual <= 0.0 else lerpf(_usual, heat, 0.004)
		blaze = lerpf(blaze, clampf(heat / maxf(_usual, 1e-4), 0.2, 2.5), 0.45)
		_height = lerpf(_height, height, 0.3)
		_across = lerpf(_across, across, 0.3)
	for i: int in mini(sites.size(), SITES):
		_heat[i] = sites[i].x

func _glow(delta: float) -> void:
	_flash = move_toward(_flash, 0.0, delta * 5.0)
	if not sim.is_running():
		blaze = lerpf(blaze, 1.0 + 0.5 * _noise.get_noise_1d(_time * 2.6), 0.2)
	var flutter: float = 0.10 * _noise.get_noise_1d(_time * 9.0) + 0.07 * _noise.get_noise_1d(_time * 21.0 + 50.0)
	light.light_energy = _base * (0.42 + 0.58 * blaze + flutter + _flash)
	low_light.light_energy = _low_base * (0.62 + 0.38 * sim.draft * blaze - flutter + _flash)
	# The light sits where the flames are, so shadows in the room move with them
	light.position = light_home + Vector3(0.05 * _noise.get_noise_1d(_time * 3.1 + 11.0), clampf(_height, light_heights.x, light_heights.y) + 0.10 * _noise.get_noise_1d(_time * 4.3), clampf(_across * 1.4, -0.35, 0.35) + 0.12 * _noise.get_noise_1d(_time * 3.7 + 99.0))
	roar.volume_db = linear_to_db(clampf(0.45 + 0.42 * blaze + 0.25 * (sim.draft - 1.0), 0.2, 1.6)) + 1.0
	roar.pitch_scale = clampf(0.92 + 0.10 * sim.draft, 0.85, 1.15)
