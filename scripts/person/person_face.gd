class_name PersonFace
extends RefCounted
## Her face: blinking, where her eyes go, and small changes of expression.

const RESTING: Dictionary = {&"squint": 0.18, &"smile": 0.12, &"press": 0.08}
const THOUGHTS: Dictionary[StringName, float] = {&"smile": 0.24, &"brow_in": 0.16, &"brow_up": 0.20, &"press": 0.24, &"part": 0.22}

var _meshes: Array[MeshInstance3D] = []
var _shapes: Array[Dictionary] = []
var _now: Dictionary[StringName, float] = {}
## What she is asked to show, 0 to 1 for each shape. Anything left out relaxes.
var mood: Dictionary[StringName, float] = {}
## 1 for a portrait: her eyes are held a little wider, as people do for one without knowing it.
var open_eyes: float = 0.0
var _blink: float = -1.0
var _next_blink: float = 2.0
var _dart: Vector2 = Vector2.ZERO
var _next_dart: float = 0.6
var _eyes: Vector2 = Vector2.ZERO
## What crosses her face when nothing is happening: a thought, not an expression.
var _mien: Dictionary[StringName, float] = {}
var _next_mien: float = 3.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init(meshes: Array[MeshInstance3D]) -> void:
	_rng.randomize()
	for m: MeshInstance3D in meshes:
		var have: Dictionary = {}
		for i: int in m.mesh.get_blend_shape_count():
			have[StringName((m.mesh as ArrayMesh).get_blend_shape_name(i))] = i
		if not have.is_empty():
			_meshes.append(m)
			_shapes.append(have)
			for k: StringName in have:
				_now[k] = 0.0

func blink() -> void:
	if _blink < 0.0:
		_blink = 0.0

## look: where the eyes point within the head, yaw and pitch. wince: eyes shut against spray.
func update(body: PersonBody, look: Vector2, wince: float, delta: float) -> void:
	_next_blink -= delta
	if _next_blink <= 0.0:
		# People blink in fits and starts, now and then twice running.
		_next_blink = _rng.randf_range(0.18, 0.35) if _rng.randf() < 0.14 else _rng.randf_range(1.8, 6.5)
		blink()
	# Eyes jump rather than glide, and a big jump often brings a blink.
	_next_dart -= delta
	if _next_dart <= 0.0:
		_next_dart = _rng.randf_range(0.35, 2.2)
		_dart = Vector2(_rng.randfn(0.0, 0.045), _rng.randfn(0.0, 0.025))
	var want: Vector2 = (look + _dart).clamp(Vector2(-0.62, -0.38), Vector2(0.62, 0.42))
	if want.distance_to(_eyes) > 0.42 and _rng.randf() < 0.5:
		blink()
	_eyes = _eyes.lerp(want, 1.0 - exp(-38.0 * delta))
	for e: StringName in [&"eye_l", &"eye_r"]:
		var head: Quaternion = body.way(&"head")
		# The eyes meet a little: nothing she looks at is infinitely far away.
		var meet: float = -0.022 if e == &"eye_l" else 0.022
		body.rot[body.id[e]] = head * Quaternion(Vector3.UP, _eyes.x + meet) * Quaternion(Vector3.RIGHT, _eyes.y)
	var lid: float = 0.0
	if _blink >= 0.0:
		_blink += delta
		# Shut fast, open slower.
		lid = smoothstep(0.0, 0.07, _blink) * (1.0 - smoothstep(0.10, 0.24, _blink))
		if _blink > 0.25:
			_blink = -1.0
	_next_mien -= delta
	if _next_mien <= 0.0:
		_next_mien = _rng.randf_range(3.5, 9.0)
		_mien.clear()
		if _rng.randf() < 0.8:
			var k: StringName = THOUGHTS.keys()[_rng.randi() % THOUGHTS.size()]
			_mien[k] = THOUGHTS[k]
	for k: StringName in _now:
		if k == &"blink_l" or k == &"blink_r":
			continue
		var goal: float = maxf(maxf(float(RESTING.get(k, 0.0)) * (1.0 - 0.7 * open_eyes if k == &"squint" else 1.0), mood.get(k, 0.0)), float(_mien.get(k, 0.0)) if mood.is_empty() else 0.0)
		_now[k] = lerpf(_now[k], goal, 1.0 - exp(-(6.0 if mood.has(k) else 2.2) * delta))
	# Lids follow the eyes down, and lift as they look up.
	var droop: float = clampf(0.05 + _eyes.y * 0.85, 0.0, 0.45) * lerpf(1.0, 0.42, open_eyes)
	var shut: float = maxf(maxf(lid, droop), maxf(wince, float(mood.get(&"shut", 0.0))))
	_now[&"blink_l"] = shut
	# No two lids shut quite together.
	_now[&"blink_r"] = lerpf(_now.get(&"blink_r", 0.0), shut, 1.0 - exp(-55.0 * delta))
	var jaw: float = maxf(_now.get(&"open", 0.0), 0.0)
	if jaw > 0.002:
		body.rot[body.id[&"jaw"]] = body.way(&"head") * Quaternion(Vector3.RIGHT, 0.02 * jaw)
	for i: int in _meshes.size():
		for k: StringName in _shapes[i]:
			_meshes[i].set_blend_shape_value(_shapes[i][k], _now[k])
