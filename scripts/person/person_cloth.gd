class_name PersonCloth
extends RefCounted
## The loose parts of her jumper: the hem, and the slack in each sleeve. Each is a small weight on a spring that is
## carried along by her, held back by the air, and pushed by the wind. The shader only ever lets the cloth stand
## away from her, never go into her.

const STEP: float = 1.0 / 120.0
## Per part: how briskly it swings (radians a second), how much of the swing is lost, how the air takes it, how far it can go.
const HEM: Vector4 = Vector4(13.0, 0.24, 3.6, 0.050)
const SLEEVE: Vector4 = Vector4(17.0, 0.26, 3.4, 0.026)

## How far each hangs from its place, in figure space: hem, left sleeve, right sleeve.
var off: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
## How hard the air streams past, for the small ripples: 0 to 1.
var ripple: float = 0.0

var _body: PersonBody
var _at: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _speed: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _from: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _owed: float = 0.0
var _awake: bool = false

func _init(body: PersonBody) -> void:
	_body = body

func wake() -> void:
	_awake = false

func _place(i: int) -> Vector3:
	return _body.at(&"pelvis") + _body.way(&"pelvis") * Vector3(0.0, -0.03, 0.0) if i == 0 else _body.at(&"forearm_l" if i == 1 else &"forearm_r").lerp(_body.at(&"hand_l" if i == 1 else &"hand_r"), 0.35)

## figure: figure space to world. air: the wind where she is, in m/s. heavy: 0 dry, 1 soaked. float_up: 1 under water.
func update(figure: Transform3D, delta: float, air: Vector3, heavy: float, float_up: float) -> void:
	var now: PackedVector3Array = PackedVector3Array()
	for i: int in 3:
		now.append(figure * _place(i))
	if not _awake or now[0].distance_to(_from[0]) > 0.6:
		_awake = true
		_at = now.duplicate()
		_from = now.duplicate()
		_speed.fill(Vector3.ZERO)
	_owed = minf(_owed + delta, 0.05)
	var steps: int = int(_owed / STEP)
	_owed -= steps * STEP
	var turn: Basis = figure.basis.inverse()
	for i: int in 3:
		var how: Vector4 = HEM if i == 0 else SLEEVE
		var rate: float = how.x * lerpf(lerpf(1.0, 0.85, heavy), 0.45, float_up)
		# Wet wool is heavy and hardly minds the wind. Water carries it more than air does.
		var drag: float = how.z * lerpf(lerpf(1.0, 0.30, heavy), 1.6, float_up)
		var carried: Vector3 = (now[i] - _from[i]) / maxf(steps * STEP, STEP) if steps > 0 else Vector3.ZERO
		for s: int in steps:
			var home: Vector3 = _from[i].lerp(now[i], float(s + 1) / steps)
			_speed[i] += ((home - _at[i]) * rate * rate + (carried - _speed[i]) * 2.0 * how.y * rate + (air - _speed[i]) * drag) * STEP
			_at[i] += _speed[i] * STEP
			var gap: Vector3 = _at[i] - home
			if gap.length() > how.w:
				_at[i] = home + gap.limit_length(how.w)
				_speed[i] = carried + (_speed[i] - carried) * 0.6
		if steps > 0:
			_from[i] = now[i]
			off[i] = turn * (_at[i] - now[i])
	if steps > 0:
		ripple = lerpf(ripple, clampf((air - _speed[0]).length() / 4.0, 0.0, 1.0) * (1.0 - 0.8 * heavy) * (1.0 - float_up), 1.0 - exp(-3.0 * steps * STEP))
