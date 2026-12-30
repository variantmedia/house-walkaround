class_name PersonTouch
extends RefCounted
## The last thing that happens to a pose before she is drawn: her body finds out what it touches, and gives way to it.
##
## Everything before this works out where she means to be. Nobody can know in advance every shelf, chair back and door
## frame that is in the way of that, so here each part of her is tried against the house as it is drawn (TouchWorld),
## from the inside out. Her trunk stands clear. Then a shoulder is on this side of a wall, so its elbow must be, and so the
## wrist, and so each joint of each finger: a part can never end up behind something the part before it is in front of.
## Within that, each is pushed out by as much of its own thickness as is in the way, and bends where she would bend.
##
## What each limb had to do is remembered, and let go of slowly. So a hand that has found its way over the edge of a table
## goes on lying there as she moves along it, and comes down again behind it, instead of having to find it every frame.

## Each part, tapered as she is: what it runs from and to, and its radius at both ends. In her sleeves and jeans.
const UPPER: Vector2 = Vector2(0.062, 0.050)
const FORE: Vector2 = Vector2(0.045, 0.034)
const THIGH: Vector2 = Vector2(0.092, 0.070)
const CALF: Vector2 = Vector2(0.068, 0.054)
const CUFF: float = 0.027
## The plain version of her wears looser things.
const LOOSER: float = 0.012
## This much of her may be in what she touches: cloth and flesh give that far, and their shaders lay them against it.
const GIVES: float = 0.003
## Wood is met at once. What is soft gives a little itself.
const TRIES: int = 3
## How quickly a limb comes back to where it means to be, for each second, and how far one goes out of its way in a frame.
const BACK: float = 5.5
const FURTHEST: float = 0.05
## How far she leans or stands off, at most, for what her trunk meets.
const STAND_OFF: float = 0.16
## How far a wrist bends for what her elbow has to go round.
const WRIST: float = 1.25
## How near to a thing a hand is when its fingers start to feel for it, and how far down a finger looks for a rest.
const FEELS: float = 0.105
const FEELS_DOWN: float = 0.022
## How far a joint of a finger goes back, and how far it folds in all.
const OPEN: Array[float] = [-0.60, -0.06, -0.20]
const SHUT: Array[float] = [1.55, 1.80, 1.25]
## The skin of a finger gives a little less than her sleeves. And there is less of it on its back.
const PAD_GIVES: float = 0.0012
const FINGER_BACK: float = 0.0068

class Limb:
	## How far the joint and the end are from where they were meant to be, in figure space.
	var joint: Vector3 = Vector3.ZERO
	var end: Vector3 = Vector3.ZERO
	## And how the hand is turned.
	var turned: Quaternion = Quaternion.IDENTITY
	## What it could not get out of by itself.
	var left: Vector3 = Vector3.ZERO
	## For an arm, how much further each joint of each finger is folded than was meant: three for each finger, then the thumb.
	var bends: PackedFloat32Array = PackedFloat32Array()
	## Which of them lie on something, and what their tips could not get out of.
	var rests: PackedByteArray = PackedByteArray()
	var poked: Vector3 = Vector3.ZERO

## Where she touches something: a point on it, which way it faces, and how wide the touch is.
class Contact:
	var at: Vector3
	var out: Vector3
	var wide: float

static var on: bool = true
## And whether each part of it is, for a test that looks at the others.
static var skip: PackedStringArray = PackedStringArray()
var arms: Array[Limb] = [Limb.new(), Limb.new()]
var legs: Array[Limb] = [Limb.new(), Limb.new()]
## Where she touches something now, in the world.
var contacts: Array[Contact] = []

var _body: PersonBody
var _figure: Transform3D
var _back: Transform3D
var _space: PhysicsDirectSpaceState3D
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _ask: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _shapes: Dictionary[StringName, Shape3D] = {}
var _hands: Array[Shape3D] = []
var _ball: SphereShape3D = SphereShape3D.new()
var _off: Vector3 = Vector3.ZERO
var _tip: Vector3 = Vector3.ZERO
var _was: Vector3 = Vector3.INF
## Where along a part, from 0 to 1, the last push came.
var _along: float = 0.0
var _far: float = FURTHEST

func _init(body: PersonBody) -> void:
	_body = body
	_ray.collision_mask = TouchWorld.LAYER
	_ray.hit_back_faces = true
	_ask.collision_mask = TouchWorld.LAYER
	dress(true)
	_ball.radius = FEELS
	for l: Limb in arms:
		l.bends.resize(15)
		l.rests.resize(5)
	# Hips and chest as they are in her jumper: wider than deep, and further forward than back.
	_shapes[&"hips"] = _barrel([[-0.075, 0.178, -0.098, 0.128], [0.075, 0.170, -0.100, 0.130]])
	_shapes[&"chest"] = _barrel([[-0.10, 0.140, -0.080, 0.138], [0.06, 0.150, -0.082, 0.146], [0.17, 0.166, -0.080, 0.110],
		[0.235, 0.172, -0.070, 0.085], [0.275, 0.110, -0.065, 0.070]])
	for k: int in 2:
		_hands.append(_palm(k))

## Her shapes in what she wears: the finer clothes or the plain ones.
func dress(fine: bool) -> void:
	var more: float = -GIVES + (0.0 if fine else LOOSER)
	for part: Array in [[&"upper", UPPER, _body.upper_arm()], [&"fore", FORE, _body.arm_length - _body.upper_arm()], [&"thigh", THIGH, _body.thigh()], [&"calf", CALF, _body.leg_length - _body.thigh()]]:
		var r: Vector2 = (part[1] as Vector2) + Vector2.ONE * more
		_shapes[part[0]] = _taper(r.x, r.y, part[2])

## A limb along +y from its joint: round, and narrower toward the end.
static func _taper(from: float, to: float, long: float) -> Shape3D:
	var points: PackedVector3Array = PackedVector3Array()
	for ring: Vector3 in [Vector3(from * 0.8, -0.015, 0.0), Vector3(from, long * 0.12, 0.0), Vector3(lerpf(from, to, 0.5), long * 0.5, 0.0), Vector3(to, long * 0.98, 0.0)]:
		for i: int in 10:
			points.append(Vector3(cos(TAU * i / 10.0) * ring.x, ring.y, sin(TAU * i / 10.0) * ring.x))
	var out: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	out.points = points
	out.margin = 0.002
	return out

## Rings of [height, half its width, how far back, how far forward].
static func _barrel(rings: Array[Array]) -> Shape3D:
	var points: PackedVector3Array = PackedVector3Array()
	for r: Array in rings:
		for i: int in 14:
			var a: float = TAU * i / 14.0
			var z: float = sin(a)
			points.append(Vector3(cos(a) * float(r[1]), r[0], z * float(r[3]) if z > 0.0 else -z * float(r[2])))
	var out: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	out.points = points
	out.margin = 0.004
	return out

## The flat of the hand from the wrist to the knuckles, in hand space.
func _palm(k: int) -> Shape3D:
	var points: PackedVector3Array = PackedVector3Array()
	var palm: Vector3 = _body.palm_rest(k)
	var hand: Vector3 = _body.rest[_body.id[StringName("hand_" + PersonBody.SIDES[k])]]
	for f: int in [0, 3]:
		var knuckle: Vector3 = _body.rest[_body.id[StringName("%s1_%s" % [PersonBody.FINGERS[f], PersonBody.SIDES[k]])]] - hand
		var across: Vector3 = (knuckle - _body.reach_way(k) * knuckle.dot(_body.reach_way(k))).normalized() * 0.006
		# Her cuffs come down over the back of her hands, and hang a little below them.
		for along: Vector3 in [Vector3(0.10, CUFF, -CUFF), Vector3(0.50, CUFF, -CUFF * 0.9), Vector3(0.62, 0.0135, -0.0115), Vector3(1.0, 0.0125, -0.0105)]:
			for thick: float in [along.y, along.z]:
				points.append(knuckle * along.x + across + palm * thick)
	var out: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	out.points = points
	out.margin = 0.002
	return out

## Forgets what the limbs were doing, for when she is put somewhere else.
func snap() -> void:
	for l: Limb in [arms[0], arms[1], legs[0], legs[1]]:
		l.joint = Vector3.ZERO
		l.end = Vector3.ZERO
		l.turned = Quaternion.IDENTITY
		l.left = Vector3.ZERO
		l.poked = Vector3.ZERO
		l.bends.fill(0.0)
		l.rests.fill(0)
	_off = Vector3.ZERO
	_tip = Vector3.ZERO
	_was = Vector3.INF
	contacts.clear()

## Lets the pose meet the house. standing: whether her feet carry her, so that she can move her hips off what is in the
## way. placed: how much she leans on something already, just so, and
## against: with her side to it, so that her arm is between. busy: for each hand, how much it is meant to be exactly where it is, on a rail or round a cup.
func meet(figure: Transform3D, delta: float, standing: bool, placed: float, against: float, busy: PackedFloat32Array) -> void:
	contacts.clear()
	if not on or TouchWorld.current == null:
		return
	_figure = figure
	_back = figure.affine_inverse()
	_space = _body.skeleton.get_world_3d().direct_space_state
	var went: float = _was.distance_to(figure.origin) if _was.is_finite() else 0.0
	_was = figure.origin
	# It has to keep up with her, but where a pose jumps, a limb goes round quickly instead of jumping too.
	_far = maxf(FURTHEST * delta * 60.0, went * 2.0)
	if standing:
		var held: PackedVector3Array = PackedVector3Array([_body.hand_of(0), _body.hand_of(1)])
		var ways: Array[Quaternion] = [_body.way(&"hand_l"), _body.way(&"hand_r")]
		if not skip.has("trunk"):
			_trunk(delta, 1.0 - placed)
		for k: int in 2:
			var hold: float = smoothstep(0.1, 0.8, busy[k])
			if hold > 0.0 and held[k].distance_squared_to(_body.hand_of(k)) > 1e-7:
				# Whatever she does with the rest of her, a hand that holds on does not come along.
				var way: Quaternion = _body.way(&"hand_l" if k == 0 else &"hand_r").slerp(ways[k], hold)
				var out: Vector3 = _body.at(&"forearm_l" if k == 0 else &"forearm_r") - _body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
				_body.reach_hand(k, held[k], out, hold)
				_body.hold_way(k, way)
		for k: int in 2:
			if not skip.has("legs"):
				_leg(k, delta)
	for k: int in 2:
		if not skip.has("arms"):
			_arm(k, busy[k], 1.0 - against, delta)

# --- Asking -----------------------------------------------------------------------

## Whether something is between a place that is clear and where a part would be. If so, the way back to this side of it,
## so far that a radius of it is clear as well.
func _past(from: Vector3, to: Vector3, r: float) -> Vector3:
	_ray.from = from
	_ray.to = to
	var hit: Dictionary = _space.intersect_ray(_ray)
	if hit.is_empty():
		return Vector3.ZERO
	var n: Vector3 = hit["normal"]
	return n * maxf(r - (to - (hit["position"] as Vector3)).dot(n), 0.0)

## How far a shape has to go, and which way, to be out of what it is in the most.
func _in_way(shape: Shape3D, at: Transform3D, wide: float) -> Vector3:
	_ask.shape = shape
	_ask.transform = at
	var met: PackedVector3Array = _space.collide_shape(_ask, 24)
	var most: float = 1e-8
	var best: int = -1
	for i: int in range(0, met.size(), 2):
		var d: float = met[i].distance_squared_to(met[i + 1])
		if d > most:
			most = d
			best = i
	if best < 0:
		return Vector3.ZERO
	var out: Vector3 = met[best + 1] - met[best]
	_along = (at.affine_inverse() * met[best + 1]).y
	if contacts.size() < 24:
		var c: Contact = Contact.new()
		c.at = met[best + 1]
		c.out = out.normalized()
		c.wide = wide
		contacts.append(c)
	return out

static func _line(from: Vector3, to: Vector3) -> Transform3D:
	var y: Vector3 = (to - from).normalized()
	var x: Vector3 = y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), from)

# --- From the inside out ----------------------------------------------------------

## Hips and chest stand clear of what is there: she takes them off it, over the same feet, and leans away with the rest.
func _trunk(delta: float, free: float) -> void:
	var keep: float = exp(-BACK * 0.7 * delta)
	_off *= keep
	_tip *= keep
	_off += (_figure.basis.inverse() * (legs[0].left + legs[1].left)) * 0.5
	_tip += (_figure.basis.inverse() * (arms[0].left + arms[1].left)) * Vector3(0.5, 0.0, 0.5)
	for i: int in TRIES:
		var hips: Vector3 = _body.at(&"pelvis") + _off + Vector3(0.0, 0.0, -0.012)
		var by: Vector3 = _level(_in_way(_shapes[&"hips"], Transform3D(_figure.basis * Basis(_body.way(&"pelvis")), _figure * hips), 0.10), hips)
		_off = (_off + by).limit_length(STAND_OFF * free)
		var chest: Vector3 = _body.at(&"spine3") + _off + _tip
		var over: Vector3 = _level(_in_way(_shapes[&"chest"], Transform3D(_figure.basis * Basis(_body.way(&"spine3")), _figure * chest), 0.10), chest)
		_tip = (_tip + over).limit_length(STAND_OFF * free)
		if by.length_squared() + over.length_squared() < 1e-7:
			break
	if _off.length_squared() < 1e-7 and _tip.length_squared() < 1e-7:
		return
	_body.shift(_off)
	var high: float = _body.at(&"spine3").y - _body.at(&"spine1").y
	_body.turn(&"spine1", Quaternion(Vector3.RIGHT, _tip.z / high) * Quaternion(Vector3.BACK, -_tip.x / high))
	_body.turn(&"neck", Quaternion(Vector3.RIGHT, -0.7 * _tip.z / high) * Quaternion(Vector3.BACK, 0.7 * _tip.x / high))
	for k: int in 2:
		var ankle: Vector3 = _body.ankle_of(k) - _off
		_body.reach_foot(k, ankle, _body.way(&"foot_l" if k == 0 else &"foot_r"))

## What a push on her trunk comes to for someone who can only step aside, in figure space. From under a shelf or over the
## edge of something she goes back toward where the rest of her is.
func _level(push: Vector3, middle: Vector3) -> Vector3:
	if push == Vector3.ZERO:
		return push
	var by: Vector3 = _figure.basis.inverse() * push
	var flat: Vector3 = Vector3(by.x, 0.0, by.z)
	if flat.length() > by.length() * 0.6:
		return flat
	var clear: Vector3 = (middle - _back * contacts[-1].at) * Vector3(1.0, 0.0, 1.0)
	return clear.normalized() * minf(by.length(), 0.02)

## An arm goes round her own body, not through it. at: a place on it, in the world; r: how thick it is there.
func _off_body(at: Vector3, r: float) -> Vector3:
	var p: Vector3 = _back * at
	var low: Vector3 = _body.at(&"pelvis")
	var high: Vector3 = _body.at(&"spine3")
	var t: float = (p.y - low.y) / maxf(high.y - low.y, 0.05)
	if t < -0.35 or t > 1.9:
		return Vector3.ZERO
	var middle: Vector3 = low.lerp(high, clampf(t, 0.0, 1.5))
	var wide: float = lerpf(0.172, 0.148, clampf(t, 0.0, 1.0)) + r
	var deep: float = 0.112 + r
	var from: Vector2 = Vector2((p.x - middle.x) / wide, (p.z - middle.z - 0.012) / deep)
	var in_: float = from.length()
	if in_ >= 1.0 or in_ < 0.05:
		return Vector3.ZERO
	from *= (1.0 / in_ - 1.0)
	return _figure.basis * Vector3(from.x * wide, 0.0, from.y * deep)

## The circle a knee or an elbow can be on, when both ends stay where they are.
static func _on_circle(joint: Vector3, from: Vector3, to: Vector3, a: float, b: float) -> Vector3:
	var line: Vector3 = to - from
	var d: float = clampf(line.length(), absf(a - b) + 0.02, (a + b) * 0.9985)
	line = line.normalized()
	var x: float = (a * a - b * b + d * d) / (2.0 * d)
	var side: Vector3 = joint - from
	side = (side - line * side.dot(line)).normalized()
	return from + line * x + side * sqrt(maxf(a * a - x * x, 0.0))

## A leg she stands on: the hip and the foot are where they are, and the knee goes round what is beside it.
func _leg(k: int, delta: float) -> void:
	var l: Limb = legs[k]
	var s: String = "_" + String(PersonBody.SIDES[k])
	var hip: Vector3 = _figure * _body.at(StringName("thigh" + s))
	var meant: Vector3 = _figure * _body.knee_of(k)
	var foot: Vector3 = _figure * _body.ankle_of(k)
	var a: float = _body.thigh()
	var b: float = _body.leg_length - a
	l.joint *= exp(-BACK * delta)
	l.left *= exp(-20.0 * delta)
	var knee: Vector3 = _on_circle(meant + _figure.basis * l.joint, hip, foot, a, b)
	var left: Vector3 = Vector3.ZERO
	for i: int in TRIES:
		var by: Vector3 = _past(hip, knee, THIGH.y)
		by += _in_way(_shapes[&"thigh"], _line(hip, knee + by), 0.08) / clampf(_along / a, 0.4, 1.0)
		by += _in_way(_shapes[&"calf"], _line(knee + by, foot), 0.06) / clampf(1.0 - _along / b, 0.4, 1.0)
		if by.length_squared() < 1e-7:
			left = Vector3.ZERO
			break
		var to: Vector3 = _on_circle(knee + by, hip, foot, a, b)
		# What going round could not do, her hips will have to.
		left = by - (to - knee)
		knee = to
	l.left = (left * Vector3(1.0, 0.0, 1.0)).limit_length(0.03)
	var off: Vector3 = _figure.basis.inverse() * (knee - meant)
	l.joint = l.joint.move_toward(off, _far)
	if l.joint.length_squared() > 1e-7:
		knee = _back * meant + l.joint
		var line: Vector3 = _body.ankle_of(k) - _body.at(StringName("thigh" + s))
		var out: Vector3 = knee - _body.at(StringName("thigh" + s))
		_body.reach_foot(k, _body.ankle_of(k), _body.way(StringName("foot" + s)), 1.0, (out - line * out.dot(line) / line.length_squared()).normalized())

## An arm: elbow, wrist and hand, each on the same side of things as the one before. A hand that holds on stays where it
## is, and only the elbow goes round.
func _arm(k: int, busy: float, free: float, delta: float) -> void:
	var l: Limb = arms[k]
	var s: String = "_" + String(PersonBody.SIDES[k])
	var spin: Quaternion = _figure.basis.get_rotation_quaternion()
	var shoulder: Vector3 = _figure * _body.at(StringName("upperarm" + s))
	var elbow_meant: Vector3 = _figure * _body.at(StringName("forearm" + s))
	var wrist_meant: Vector3 = _figure * _body.hand_of(k)
	var turn_meant: Quaternion = spin * _body.way(StringName("hand" + s))
	var a: float = _body.upper_arm()
	var b: float = _body.arm_length - a
	var keep: float = exp(-BACK * delta)
	l.joint *= keep
	l.end *= keep
	l.turned = Quaternion.IDENTITY.slerp(l.turned, keep)
	# A hand that holds something was fitted to it, and stays: whatever else is there, her elbow has to see to.
	var hold: float = smoothstep(0.1, 0.8, busy)
	var most: float = lerpf(0.60, 0.001, hold)
	l.turned = l.turned.slerp(Quaternion.IDENTITY, hold)
	var elbow: Vector3 = elbow_meant + _figure.basis * l.joint
	var wrist: Vector3 = wrist_meant + _figure.basis * l.end.limit_length(most)
	var turned: Quaternion = spin * l.turned * spin.inverse() * turn_meant
	var reach: Vector3 = _body.reach_way(k)
	elbow = shoulder + (elbow - shoulder).normalized() * a
	if most < 0.1:
		elbow = _on_circle(elbow, shoulder, wrist, a, b)
	else:
		wrist = elbow + (wrist - elbow).normalized() * b
	l.left = Vector3.ZERO
	# What her fingertips ran into and could not fold out of, the whole hand draws back from.
	wrist += l.poked
	l.poked = Vector3.ZERO
	for i: int in TRIES:
		var moved: float = 0.0
		var by: Vector3 = _past(shoulder, elbow, UPPER.y)
		var close: Vector3 = _in_way(_shapes[&"upper"], _line(shoulder, elbow + by), 0.06)
		var down: float = clampf(_along / a, 0.0, 1.0) if close != Vector3.ZERO else 1.0
		by += close * minf(down / 0.35, 1.0) / maxf(down, 0.35)
		# Up at the shoulder it is her chest that has to give.
		l.left = close * (1.0 - down)
		moved += by.length_squared()
		if by != Vector3.ZERO:
			var out: Vector3 = _off_body(elbow + by, UPPER.y * 0.8)
			l.left += (by if out.dot(by) < 0.0 else Vector3.ZERO) * 0.5
			by += out
		elbow = shoulder + (elbow + by - shoulder).normalized() * a
		by = _past(elbow, wrist, FORE.y)
		if by.length_squared() > 0.0009:
			# In something from above. It may be nearer to come out of its side, toward her.
			var middle: Vector3 = _figure * (_body.at(&"spine2") * Vector3(1.0, 0.0, 1.0))
			middle.y = wrist.y
			var other: Vector3 = _past(middle, wrist, FORE.y)
			if other != Vector3.ZERO and other.length_squared() < by.length_squared():
				by = other
		var push: Vector3 = _in_way(_shapes[&"fore"], _line(elbow, wrist + by), 0.05)
		var t: float = clampf(_along / b, 0.0, 1.0)
		wrist += by + push / maxf(t, 0.4)
		elbow += push * (1.0 - t) * 0.6
		moved += by.length_squared() + push.length_squared()
		if by != Vector3.ZERO or push != Vector3.ZERO:
			wrist += _off_body(wrist, FORE.y * 0.8)
		# The hand gives at the wrist first.
		var way: Vector3 = turned * reach
		by = _past(wrist, wrist + way * 0.088, 0.012)
		by += _in_way(_hands[k], Transform3D(Basis(turned), wrist + by * 0.3), 0.05)
		if by != Vector3.ZERO:
			var bend: float = clampf(by.length() / 0.075, 0.0, 0.45) * (1.0 - hold)
			var axis: Vector3 = way.cross(by)
			if axis.length_squared() > 1e-9:
				turned = Quaternion(axis.normalized(), bend * axis.length() / by.length()) * turned
			wrist += by * 0.55
			moved += by.length_squared()
		if (wrist - wrist_meant).length() > most:
			wrist = wrist_meant + (wrist - wrist_meant).limit_length(most)
		if most < 0.1:
			elbow = _on_circle(elbow, shoulder, wrist, a, b)
		else:
			wrist = elbow + (wrist - elbow).normalized() * b
		if moved < 1e-7:
			break
	if hold > 0.5:
		# But not so far round that her wrist would hurt.
		for i: int in 6:
			if (wrist - elbow).angle_to(turned * reach) < WRIST:
				break
			elbow = _on_circle(elbow.lerp(elbow_meant, 0.3), shoulder, wrist, a, b)
	var inverse: Basis = _figure.basis.inverse()
	l.joint = l.joint.move_toward(inverse * (elbow - elbow_meant), _far) * free
	l.end = l.end.move_toward(inverse * (wrist - wrist_meant), _far * 1.4) * free
	l.turned = Quaternion.IDENTITY.slerp((spin.inverse() * turned * turn_meant.inverse() * spin).normalized(), free)
	if l.joint.length_squared() + l.end.length_squared() > 1e-7 or absf(l.turned.w) < 0.99999:
		var from: Vector3 = _body.at(StringName("upperarm" + s))
		var out: Vector3 = _back * elbow_meant + l.joint - from
		var h: int = _body.id[StringName("hand" + s)]
		var way: Quaternion = (l.turned * _body.rot[h]).normalized()
		_body.reach_hand(k, _back * wrist_meant + l.end, out, 1.0, 0.0)
		_body.hold_way(k, way)

# --- Fingers ----------------------------------------------------------------------

## Each finger finds out for itself what is there, after the hand has come to where it will be. From the knuckle outward,
## each joint folds or opens until the next is on the same side as it is, with room for its skin. And in a hand that lies
## on something, a finger that does not touch it yet goes down until it does. So a hand on a cushion, a stone wall and the
## edge of a table are three different hands, and none of them was ever posed.
func fingers(delta: float, busy: PackedFloat32Array) -> void:
	if not on or skip.has("fingers") or TouchWorld.current == null or _space == null:
		return
	for k: int in 2:
		var l: Limb = arms[k]
		_ask.shape = _ball
		_ask.transform = Transform3D(Basis.IDENTITY, _figure * (_body.palm_of(k) + _body.way(&"hand_l" if k == 0 else &"hand_r") * _body.reach_way(k) * 0.03))
		var near: bool = not _space.collide_shape(_ask, 1).is_empty()
		if not near:
			l.rests.fill(0)
			var most: float = 0.0
			for i: int in 15:
				l.bends[i] *= exp(-9.0 * delta)
				most = maxf(most, absf(l.bends[i]))
			if most < 0.002:
				l.bends.fill(0.0)
				continue
		# It lies on something, or holds it.
		var lies: bool = near and (busy[k] > 0.3 or l.end.length() > 0.002 or absf(l.turned.w) < 0.9999)
		for f: int in 5:
			_finger(k, f, near, lies, busy[k], delta)

func _finger(k: int, f: int, near: bool, lies: bool, busy: float, delta: float) -> void:
	var l: Limb = arms[k]
	var spin: Basis = _figure.basis
	var carried: Quaternion = Quaternion.IDENTITY
	var rested: bool = l.rests[f] == 1
	var keep: float = exp(-(1.5 if rested and lies else 9.0) * delta)
	# A finger that holds on already is about right.
	var most: float = lerpf(1.2, 0.30, busy)
	var closer: float = lerpf(1.2, 0.03, busy)
	var touching: bool = false
	var knuckle: Vector3
	var tip: Vector3
	var pad: Vector3
	for j: int in 3:
		var i: int = _body.finger_bone(k, f, j)
		var up: int = _body.parent[i]
		if j > 0:
			_body.pos[i] = _body.pos[up] + _body.rot[up] * (_body.rest[i] - _body.rest[up])
		_body.rot[i] = carried * _body.rot[i]
		var axis: Vector3 = _body.rot[i] * _body.fold_axis(k, f, j)
		var long: float = PersonGrip.TIP[f] if j == 2 else _body.rest[i].distance_to(_body.rest[_body.finger_bone(k, f, j + 1)])
		var thick: float = (PersonGrip.PAD[j] if f < 4 else PersonGrip.THUMB_PAD + (2 - j) * 0.002) - PAD_GIVES
		var straight: Vector3 = _body.rot[i] * _body.onward(k, f, j)
		var folded: float = _body.folded[k * 12 + f * 3 + j] if f < 4 else 0.0
		var n: int = f * 3 + j
		var least: float = maxf(-most, (OPEN[j] - folded) if f < 4 else -0.45)
		var furthest: float = minf(closer, (SHUT[j] - folded) if f < 4 else 0.45)
		var was: float = l.bends[n]
		var bend: float = clampf(was * keep, least, furthest)
		if near:
			var from: Vector3 = _figure * _body.pos[i]
			if j == 0:
				knuckle = from
			var about: Vector3 = (spin * axis).normalized()
			for try: int in 2:
				var way: Vector3 = (spin * straight).rotated(about, bend)
				pad = about.cross(way)
				var by: float = _bent(from, way, pad, long, thick, j == 2)
				if by == 0.0:
					break
				touching = true
				var to: float = clampf(bend + by, least, furthest)
				if j == 2 and try == 1 and absf(bend + by - to) > 0.05:
					l.poked += _poke
				bend = to
			tip = from + (spin * straight).rotated(about, bend) * (long - (thick if j == 2 else 0.0))
			bend = clampf(bend, was - 22.0 * delta, was + 22.0 * delta)
		l.bends[n] = bend
		var turn: Quaternion = Quaternion(axis.normalized(), bend)
		_body.rot[i] = (turn * _body.rot[i]).normalized()
		carried = turn * carried
	l.poked = l.poked.limit_length(0.02)
	# Down onto what the hand lies on.
	var rests: bool = touching
	if lies and f < 4 and pad != Vector3.ZERO:
		var thick: float = PersonGrip.PAD[2] - PAD_GIVES
		var gap: float = _gap(tip, pad, thick + FEELS_DOWN) - thick
		if gap < 0.001:
			rests = true
		elif gap < FEELS_DOWN:
			rests = true
			var by: float = minf(gap / maxf(knuckle.distance_to(tip), 0.03), 4.0 * delta)
			# All of it goes down, unless a nearer joint lies there already: then it folds over the edge.
			if not touching:
				l.bends[f * 3] = minf(l.bends[f * 3] + by, closer)
			else:
				l.bends[f * 3 + 1] = minf(l.bends[f * 3 + 1] + by * 0.8, minf(closer, 0.7))
				l.bends[f * 3 + 2] = minf(l.bends[f * 3 + 2] + by * 0.8, minf(closer, 0.5))
	l.rests[f] = 1 if rests else 0

var _poke: Vector3 = Vector3.ZERO

## How far one part of a finger has to fold (more than 0) or open to be clear, by what is there. way: along it; pad: out of
## the side it touches with.
func _bent(from: Vector3, way: Vector3, pad: Vector3, long: float, thick: float, last: bool) -> float:
	_poke = Vector3.ZERO
	_ray.from = from
	_ray.to = from + way * (long - (0.0 if last else 0.001))
	var hit: Dictionary = _space.intersect_ray(_ray)
	if not hit.is_empty():
		var n: Vector3 = hit["normal"]
		var deep: float = thick * 0.8 - (_ray.to - (hit["position"] as Vector3)).dot(n)
		var side: float = n.dot(pad)
		# Straight on into something, a finger folds.
		var turn: float = maxf(absf(side), 0.3) * (-1.0 if side < -0.12 else 1.0)
		_poke = n * deep * 0.5
		return clampf(deep / (long * turn), -0.8, 0.8)
	var end: Vector3 = from + way * (long - thick * 0.8 if last else long)
	var by: float = 0.0
	var gap: float = _gap(end, pad, thick)
	if gap < thick:
		by = -(thick - gap) / long
	gap = _gap(from + way * long * 0.5, pad, thick)
	if gap < thick:
		by = minf(by, -(thick - gap) / (long * 0.5))
	if by == 0.0:
		gap = _gap(end, -pad, FINGER_BACK)
		if gap < FINGER_BACK:
			by = (FINGER_BACK - gap) / long
	return by if absf(by) > 0.004 else 0.0

func _gap(from: Vector3, way: Vector3, far: float) -> float:
	_ray.from = from
	_ray.to = from + way * far
	var hit: Dictionary = _space.intersect_ray(_ray)
	return far if hit.is_empty() else from.distance_to(hit["position"])
