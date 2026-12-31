class_name PersonHair
extends RefCounted
## Her ponytail: a chain of points that hangs, swings, lands on her back and floats in water.

const BONES: int = 6
const STEP: float = 1.0 / 120.0
## The air about her goes along with her by this much, or her hair would stream out behind her at a walk.
const CARRIED: float = 0.82
## Faster than this, in metres a second, it streams no further.
const STREAMS: float = 3.2
## As she gathers speed it comes along by this much instead of being left behind, or it would stand out flat at every start.
const COMES_ALONG: float = 0.5

var _body: PersonBody
var _ids: PackedInt32Array = PackedInt32Array()
var _length: PackedFloat32Array = PackedFloat32Array()
var _rest_way: PackedVector3Array = PackedVector3Array()
var _at: PackedVector3Array = PackedVector3Array()
var _was: PackedVector3Array = PackedVector3Array()
var _owed: float = 0.0
var _awake: bool = false
var _going: Vector3 = Vector3.ZERO

func _init(body: PersonBody) -> void:
	_body = body
	for i: int in BONES:
		_ids.append(body.id[StringName("tail%d" % (i + 1))])
	for i: int in BONES:
		var next: Vector3 = body.rest[_ids[i + 1]] if i < BONES - 1 else body.rest[_ids[i]] * 2.0 - body.rest[_ids[i - 1]]
		_length.append(next.distance_to(body.rest[_ids[i]]))
		_rest_way.append((next - body.rest[_ids[i]]).normalized())
	_at.resize(BONES + 1)
	_was.resize(BONES + 1)

func wake() -> void:
	_awake = false

## figure: figure space to world. float_up: 0 in air, 1 under water. wind in m/s. heavy: soaked.
func update(figure: Transform3D, delta: float, float_up: float, wind: Vector3, heavy: float) -> void:
	var head: Quaternion = _body.way(&"head")
	var root: Vector3 = figure * _body.pos[_ids[0]]
	if not _awake or _at[0].distance_to(root) > 0.8:
		_awake = true
		_at[0] = root
		for i: int in BONES:
			_at[i + 1] = _at[i] + figure.basis * (head * _rest_way[i]) * _length[i]
		_was = _at.duplicate()
		_going = Vector3.ZERO
	_owed = minf(_owed + delta, 0.05)
	var from: Vector3 = _at[0]
	var steps: int = int(_owed / STEP)
	_owed -= steps * STEP
	var pull: Vector3 = Vector3.DOWN * lerpf(9.8, -0.5, float_up)
	var keep: float = exp(-STEP * lerpf(lerpf(6.5, 5.0, heavy), 6.0, float_up))
	# What it rests against: the back of the head, the neck in its collar, and the back.
	var skull: Vector3 = figure * (_body.at(&"head") + head * Vector3(0.0, 0.085, 0.022))
	var collar: Vector3 = figure * (_body.at(&"neck") + _body.way(&"neck") * Vector3(0.0, 0.045, 0.0))
	var back: Vector3 = figure * (_body.at(&"spine4") + _body.way(&"spine4") * Vector3(0.0, 0.03, -0.005))
	var low: Vector3 = figure * (_body.at(&"spine2") + _body.way(&"spine2") * Vector3(0.0, 0.06, 0.012))
	# It may swing past her ear, but not round her neck: her shoulders and collar are in the way.
	var behind: Vector3 = figure.basis * (head * Vector3(0.0, 0.0, -1.0))
	var pulled: Vector3 = Vector3.ZERO
	if steps > 0:
		var went: Vector3 = (root - from) / steps
		var level: Vector3 = (_going * Vector3(1.0, 0.0, 1.0)).lerp(went * Vector3(1.0, 0.0, 1.0), 1.0 - exp(-6.0 * steps * STEP))
		var was_level: Vector3 = _going * Vector3(1.0, 0.0, 1.0)
		if level.length() > was_level.length():
			pulled = (level - was_level) * COMES_ALONG * (1.0 - float_up) / steps
		# In a fall as well, or it would stand on end; the rise and fall of a step is no fall.
		var fall: float = signf(went.y) * maxf(absf(went.y) - 0.6 * STEP, 0.0)
		_going = level + Vector3.UP * lerpf(_going.y, fall, 1.0 - exp(-18.0 * steps * STEP))
	var level_: Vector3 = _going * Vector3(1.0, 0.0, 1.0)
	var along: Vector3 = (_going * CARRIED + (level_ - level_.limit_length(STREAMS * STEP)) * (1.0 - CARRIED)) * (1.0 - float_up)
	for s: int in steps:
		_at[0] = from.lerp(root, float(s + 1) / steps)
		_was[0] = _at[0]
		for i: int in range(1, BONES + 1):
			var speed: Vector3 = along + (_at[i] - _was[i] - along) * keep + pulled
			_was[i] = _at[i]
			_at[i] += speed.limit_length(maxf(4.0 * STEP, _going.length() + STEP)) + (pull + wind * (1.1 - 0.6 * heavy)) * STEP * STEP
		for pass_: int in 2:
			for i: int in BONES:
				var gap: Vector3 = _at[i + 1] - _at[i]
				var d: float = maxf(gap.length(), 1e-5)
				var fix: Vector3 = gap * (1.0 - _length[i] / d)
				if i == 0:
					_at[1] -= fix
				else:
					_at[i] += fix * 0.35
					_at[i + 1] -= fix * 0.65
			for i: int in range(1, BONES + 1):
				_at[i] = _out_of(_at[i], skull, 0.112 if i > 1 else 0.104)
				_at[i] = _out_of(_at[i], collar, 0.080)
				_at[i] = _out_of_capsule(_at[i], back, low, 0.108)
				var past: float = (_at[i] - collar).dot(behind) - 0.045
				if past < 0.0:
					_at[i] -= behind * past
					# Stopped, not thrown back.
					_was[i] -= behind * ((_was[i] - _at[i]).dot(behind))
			# Gathered hair is stiff where it leaves the tie.
			var first: Vector3 = _at[0] + figure.basis * (head * _rest_way[0]) * _length[0]
			_at[1] = _at[1].lerp(first, 0.10)
	var inverse: Basis = figure.basis.inverse()
	for i: int in BONES:
		var want: Vector3 = (inverse * (_at[i + 1] - _at[i])).normalized()
		var have: Vector3 = head * _rest_way[i]
		_body.rot[_ids[i]] = (Quaternion(have, want) if have.dot(want) > -0.999 else Quaternion.IDENTITY) * head

func _out_of(p: Vector3, c: Vector3, r: float) -> Vector3:
	var d: Vector3 = p - c
	var l: float = d.length()
	return p if l > r or l < 1e-5 else c + d * (r / l)

func _out_of_capsule(p: Vector3, a: Vector3, b: Vector3, r: float) -> Vector3:
	return _out_of(p, Geometry3D.get_closest_point_to_segment(p, a, b), r)
