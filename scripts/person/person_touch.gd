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
const UPPER: Vector2 = Vector2(0.067, 0.052)
const FORE: Vector2 = Vector2(0.050, 0.037)
const THIGH: Vector2 = Vector2(0.092, 0.070)
const CALF: Vector2 = Vector2(0.068, 0.054)
const CUFF: float = 0.027
## The plain version of her wears looser things.
const LOOSER: float = 0.012
## This much of her may be in what she touches: cloth and flesh give that far, and their shaders lay them against it.
const GIVES: float = 0.003
## Wood is met at once. What is soft gives a little itself.
const TRIES: int = 3
## The same for an arm that lies on her.
const LAYS: int = 8
## How much of the way it was pushed out it keeps from one frame to the next. The rest is what pulls it back.
const SLIDES: float = 0.93
## Every so many times it looks afresh.
const AFRESH: int = 6
## For how many frames her fingers may go on settling by each other.
const SETTLES: int = 60
## How quickly a limb comes back to where it means to be, for each second, and how far one goes out of its way in a frame.
const BACK: float = 5.5
const FURTHEST: float = 0.05
## How far round her elbow may swing to clear her, in radians.
const SWINGS: Array[float] = [0.0, 0.2, -0.2, 0.4, -0.4, 0.65, -0.65, 0.95, -0.95, 1.3, -1.3]
## An arm that rests on her keeps its place until something has moved this far, once it has had this many frames to find it.
const STIRS: float = 0.005
const FINDS: int = 14
## How far the wool of a sleeve gives where her arm lies on her.
const SQUASHED: float = 0.007
## How much an arm that only her own body is in the way of may speed up or slow down in a frame, in metres a frame.
const GENTLY: float = 0.007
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

class Going:
	## How something of hers gets from where it was to where there is room, from one frame to the next. Between two things
	## there may be no place that is clear of both, and each frame would send it back to the other. Every time it turns
	## round it goes less far, so it settles between them; and while it rests against something it keeps still.
	var at: Vector3 = Vector3.ZERO
	var step: Vector3 = Vector3.ZERO
	var calm: float = 1.0
	var late: bool = false

	## Goes where something is. If that jumps, it goes there gently, until it has caught up.
	func follow(goal: Vector3, far: float, gently: float) -> void:
		var by: Vector3 = goal - at
		late = gently < INF and by.length() > (0.002 if late else 0.007)
		if late:
			on(goal, far, true, 0.0005, gently)
		else:
			step = by.limit_length(far)
			at = goal

	## gently: how much its speed may change in a frame. The house stops a hand short; from her own body it eases away.
	func on(goal: Vector3, far: float, touching: bool, small: float = 0.0014, gently: float = INF) -> Vector3:
		var by: Vector3 = (goal - at).limit_length(far)
		if gently < INF:
			var left: float = (goal - at).length()
			# At rest it stays where it is: what is left is only her breath, and guesswork.
			if left < small * 2.5 and step.length() < small:
				step = Vector3.ZERO
				return at
			# No faster than it can still stop from.
			var fast: Vector3 = (goal - at).limit_length(minf(left * 0.45, sqrt(1.2 * gently * left)))
			step += (fast - step).limit_length(gently)
			at += step
			calm = 1.0
			return at
		if touching and by.length_squared() < small * small:
			step = Vector3.ZERO
			return at
		# Only what it does against something counts: a hair's breadth back and forth in the air must not leave it slow when
		# it does meet something.
		if touching and by.dot(step) < 0.0 and step.length_squared() > small * small * 0.25:
			calm = maxf(calm * 0.45, 0.04)
		else:
			calm = minf(calm * (1.35 if touching else 1.8), 1.0)
		step = by * calm
		at += step
		return at

class Place:
	## Where an arm is clear of the rest of her: how far its wrist and elbow are from where they were meant to be, how its hand
	## is turned, how far round her elbow has swung, and how deep it is in her still.
	var end: Vector3 = Vector3.ZERO
	var joint: Vector3 = Vector3.ZERO
	var turn: Vector3 = Vector3.ZERO
	var swung: float = 0.0
	var deep: float = 0.0
	var touching: bool = false

	func cost() -> float:
		return deep * 3.0 + end.length() + turn.length() * 0.05

class Lies:
	## An arm that her own body is in the way of.
	var end: Vector3 = Vector3.ZERO
	var joint: Vector3 = Vector3.ZERO
	var turn: Vector3 = Vector3.ZERO
	var end_goes: Going = Going.new()
	var joint_goes: Going = Going.new()
	var turn_goes: Going = Going.new()
	var touching: bool = false
	## How far her elbow is from where it was meant to be.
	var elbow: Vector3 = Vector3.ZERO
	## The place it has found, before the hand is laid down there; where the hand was meant to be then; and for how many frames
	## it has looked only from there.
	var place: Place = null
	var meant: Vector3 = Vector3.INF
	var since: int = 0
	## Where everything was when it last looked for its place, and for how many frames nothing has moved since.
	var looked: PackedVector3Array = PackedVector3Array()
	var still: int = 0
	## The same, but for the fingers of her other hand.
	var quiet: int = 0
	## 1 for an arm that was at rest: it shifts slowly. 0 while she moves it about.
	var lazy: float = 0.0
	var wrist_was: Vector3 = Vector3.INF

class Limb:
	## How far the joint and the end are from where they were meant to be, in figure space.
	var joint: Vector3 = Vector3.ZERO
	var end: Vector3 = Vector3.ZERO
	## In a seat: where the hip and the ankle were when it last looked for room, and what it found for knee and ankle.
	var tried_from: Array[Vector3] = [Vector3.INF, Vector3.INF]
	var room: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var joint_goes: Going = Going.new()
	var end_goes: Going = Going.new()
	var turn_goes: Going = Going.new()
	## And how the hand is turned.
	var turned: Quaternion = Quaternion.IDENTITY
	## How much of that turn she leaves out, so that her fingers do not go into her: 0 to 1.
	var hers: float = 0.0
	## Her elbow and her hand as they are seen, which may still be on their way there.
	var joint_seen: Going = Going.new()
	var end_seen: Going = Going.new()
	## Where an arm of hers was meant to be when it last had to look for its place, for how long that has held, and whether it
	## has found it.
	var stood: PackedVector3Array = PackedVector3Array()
	var stayed: int = 0
	var held: bool = false
	## The same for what her own body does to an arm (_off_her), which comes first: where its wrist and elbow go and how its hand
	## turns, and where they are on the way there.
	var lies: Lies = Lies.new()
	## What it could not get out of by itself.
	var left: Vector3 = Vector3.ZERO
	## For an arm, how much further each joint of each finger is folded than was meant: three for each finger, then the thumb.
	var bends: PackedFloat32Array = PackedFloat32Array()
	## Which of them lie on something, and what their tips could not get out of.
	var rests: PackedByteArray = PackedByteArray()
	var poked: Vector3 = Vector3.ZERO

## The parts of her that flatten against what they touch, left before right, and how far round the touch.
enum Part { UPPER_L, UPPER_R, FORE_L, FORE_R, PALM_L, PALM_R, THIGH_L, THIGH_R, CALF_L, CALF_R, HIPS, CHEST, FOOT }
const WIDE: Array[float] = [0.12, 0.12, 0.12, 0.12, 0.07, 0.07, 0.15, 0.15, 0.14, 0.14, 0.19, 0.19]
## What each of her meshes has of them.
const ON: Dictionary[StringName, Array] = {
	&"Jumper": [Part.UPPER_L, Part.UPPER_R, Part.FORE_L, Part.FORE_R, Part.PALM_L, Part.PALM_R, Part.HIPS, Part.CHEST],
	&"Jeans": [Part.THIGH_L, Part.THIGH_R, Part.CALF_L, Part.CALF_R, Part.HIPS],
	&"Skin": [Part.PALM_L, Part.PALM_R],
}
## As far as cloth and flesh are pressed in. What is further in is not pressed, but on the other side.
const PRESSED: float = 0.034
## How far a cushionless seat presses into the backs of her thighs.
const SAT: float = 0.026

## Where a part of her touches something, in the world: a point on it, which way it faces, and how much of it there is yet.
class Felt:
	var at: Vector3
	var out: Vector3
	var strength: float = 0.0
	var next_at: Vector3
	var next_out: Vector3
	var now: bool = false

static var on: bool = true
## And whether each part of it is, for a test that looks at the others.
static var skip: PackedStringArray = PackedStringArray()
var arms: Array[Limb] = [Limb.new(), Limb.new()]
var legs: Array[Limb] = [Limb.new(), Limb.new()]
## How free each foot is to go round things: 1 in the air, 0 on the ground and for the last of its way there.
var lifted: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
## Whether she is reaching for something in particular: a knob, a switch, a cup.
var reaching: bool = false
## How far a foot may go out of its way.
var way_off: float = 0.16
## Which way and how far each foot on the ground would have to go for that leg to be clear, in the world. Nothing moves it
## from here: she has to pick it up.
var snagged: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## How much each hand means to lie on what is there, so that its fingers go down to it.
var lays: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
## How far a hand that is exactly where it is meant to be may still be moved. One laid on the back of a chair was fitted to
## one line across it, and the next slat may be higher.
var gives: PackedFloat32Array = PackedFloat32Array([0.001, 0.001])
## Where she touches something now, by Part.
var felt: Array[Felt] = []
## Whether what she sits on gives under her, so that nothing hard presses into her from below.
var cushioned: bool = false
## For seats: her soles.
var soles: PersonSoles
## The rest of her, for her arms and fingers.
var own: PersonSelf
## Which arm lies over the other, and so goes round it.
var over: int = 1

var _body: PersonBody
var _figure: Transform3D
var _back: Transform3D
var _space: PhysicsDirectSpaceState3D
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _own_ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _ask: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
## Whether there is anything of the house near the hand that is being looked at, and anything of her.
var _near_house: bool = true
var _near_own: bool = false
var _shapes: Dictionary[StringName, Shape3D] = {}
var _hands: Array[Shape3D] = []
## The same with its cuff squashed, as against herself.
var _own_hands: Array[Shape3D] = []
var _soft_hands: Array[Shape3D] = []
var _pressed: Dictionary[StringName, bool] = {}
var _boots: Array[Shape3D] = []
## Reaches from the middle of a finger past both its ends.
var _finger_ball: SphereShape3D = SphereShape3D.new()
## For how many frames she has stood where she is.
var _still: int = 0
## Whose turn it is to feel the rest of her.
var _turn: int = 0
var _ball: SphereShape3D = SphereShape3D.new()
var _off: Vector3 = Vector3.ZERO
var _tip: Vector3 = Vector3.ZERO
var _off_goes: Going = Going.new()
var _tip_goes: Going = Going.new()
var _was: Vector3 = Vector3.INF
## Where along a part, from 0 to 1, the last push came.
var _along: float = 0.0
## And where it was.
var _met: Vector3 = Vector3.ZERO
var _far: float = FURTHEST
var _seated: bool = false

func _init(body: PersonBody) -> void:
	_body = body
	own = PersonSelf.new(body)
	_own_ray.hit_back_faces = false
	_ray.collision_mask = TouchWorld.LAYER
	_ray.hit_back_faces = true
	_ask.collision_mask = TouchWorld.LAYER
	dress(true)
	_finger_ball.radius = 0.055
	_ball.radius = FEELS
	for i: int in WIDE.size():
		felt.append(Felt.new())
	for l: Limb in arms:
		l.bends.resize(15)
		l.rests.resize(5)
	# Hips and chest as they are in her jumper: wider than deep, and further forward than back.
	_shapes[&"hips"] = _barrel([[-0.075, 0.178, -0.098, 0.128], [0.075, 0.170, -0.100, 0.130]])
	_shapes[&"chest"] = _barrel([[-0.10, 0.140, -0.080, 0.138], [0.06, 0.150, -0.082, 0.146], [0.17, 0.166, -0.080, 0.110],
		[0.235, 0.172, -0.070, 0.085], [0.275, 0.110, -0.065, 0.070]])
	for k: int in 2:
		_hands.append(_palm(k))
		_own_hands.append(_palm(k, CUFF, true))
		_soft_hands.append(_palm(k, CUFF - SQUASHED, true))
		_boots.append(_boot(k))

## Her shapes in what she wears: the finer clothes or the plain ones.
func dress(fine: bool) -> void:
	own.dress(fine)
	var more: float = -GIVES + (0.0 if fine else LOOSER)
	for part: Array in [[&"upper", UPPER, _body.upper_arm()], [&"fore", FORE, _body.arm_length - _body.upper_arm()], [&"thigh", THIGH, _body.thigh()], [&"calf", CALF, _body.leg_length - _body.thigh()]]:
		var r: Vector2 = (part[1] as Vector2) + Vector2.ONE * more
		_shapes[part[0]] = _taper(r.x, r.y, part[2])
		if part[0] == &"fore":
			_shapes[&"sleeve"] = _taper(r.x - SQUASHED, r.y - SQUASHED, part[2])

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
## thumb: with the root of her thumb, which lies against her when she lays a hand on herself.
func _palm(k: int, cuff: float = CUFF, thumb: bool = false) -> Shape3D:
	var points: PackedVector3Array = PackedVector3Array()
	var palm: Vector3 = _body.palm_rest(k)
	var hand: Vector3 = _body.rest[_body.id[StringName("hand_" + PersonBody.SIDES[k])]]
	for f: int in [0, 3]:
		var knuckle: Vector3 = _body.rest[_body.id[StringName("%s1_%s" % [PersonBody.FINGERS[f], PersonBody.SIDES[k]])]] - hand
		var across: Vector3 = (knuckle - _body.reach_way(k) * knuckle.dot(_body.reach_way(k))).normalized() * 0.006
		# Her cuffs come down over the back of her hands, and hang a little below them.
		for along: Vector3 in [Vector3(0.10, cuff, -cuff), Vector3(0.50, cuff, -cuff * 0.9), Vector3(0.62, 0.0135, -0.0115), Vector3(1.0, 0.0125, -0.0105)]:
			for thick: float in [along.y, along.z]:
				points.append(knuckle * along.x + across + palm * thick)
	if thumb:
		var root: Vector3 = _body.rest[_body.finger_bone(k, 4, 0)] - hand
		var next: Vector3 = _body.rest[_body.finger_bone(k, 4, 1)] - hand
		for at: Vector3 in [root, next]:
			points.append(at + palm * 0.010)
			points.append(at - palm * 0.009)
	var out: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	out.points = points
	out.margin = 0.002
	return out

## A boot from just above its sole, in the space of the foot.
func _boot(k: int) -> Shape3D:
	var side: Vector3 = Vector3(1.0 if k == 0 else -1.0, 1.0, 1.0)
	var ankle: Vector3 = _body.rest[_body.id[StringName("foot_" + PersonBody.SIDES[k])]]
	var points: PackedVector3Array = PackedVector3Array()
	for i: int in PersonSoles.POINTS.size():
		for high: float in [0.006, 0.055 if i >= PersonSoles.TOES_FROM else 0.10]:
			points.append((PersonSoles.POINTS[i] * Vector3(0.98, 0.0, 0.98) + Vector3(0.003, high, 0.0)) * side - ankle)
	var out: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	out.points = points
	out.margin = 0.002
	return out

## Forgets what the limbs were doing, for when she is put somewhere else.
func snap() -> void:
	for l: Limb in [arms[0], arms[1], legs[0], legs[1]]:
		l.joint = Vector3.ZERO
		l.end = Vector3.ZERO
		l.joint_goes = Going.new()
		l.turn_goes = Going.new()
		l.tried_from = [Vector3.INF, Vector3.INF]
		l.end_goes = Going.new()
		l.turned = Quaternion.IDENTITY
		l.left = Vector3.ZERO
		l.poked = Vector3.ZERO
		l.bends.fill(0.0)
		l.rests.fill(0)
	_off = Vector3.ZERO
	_tip = Vector3.ZERO
	_off_goes = Going.new()
	_tip_goes = Going.new()
	_was = Vector3.INF
	for f: Felt in felt:
		f.strength = 0.0
		f.now = false

## Lets the pose meet the house. standing: whether her feet carry her, so that she can move her hips off what is in the
## way. seated: whether a seat does. placed: how much she leans on something already, just so, and
## against: with her side to it, so that her arm is between. busy: for each hand, how much it is meant to be exactly where it is, on a rail or round a cup.
func meet(figure: Transform3D, delta: float, standing: bool, seated: bool, placed: float, against: float, busy: PackedFloat32Array) -> void:
	for f: Felt in felt:
		f.now = false
	if not on or TouchWorld.current == null:
		return
	_figure = figure
	_seated = seated
	_back = figure.affine_inverse()
	_space = _body.skeleton.get_world_3d().direct_space_state
	var went: float = _was.distance_to(figure.origin) if _was.is_finite() else 0.0
	_was = figure.origin
	_still = _still + 1 if went < 0.001 else 0
	# It has to keep up with her, but where a pose jumps, a limb goes round quickly instead of jumping too.
	_far = maxf(FURTHEST * delta * 60.0, went * 2.0)
	if standing:
		var held: Array[Transform3D] = _where_hands_are()
		# What her legs are up against moves her hips, but not away from what she reaches for.
		if reaching:
			for l: Limb in legs:
				l.left = Vector3.ZERO
		if not skip.has("trunk"):
			_trunk(delta, 1.0 - placed)
		_keep_hold(held, busy)
		for k: int in 2:
			if not skip.has("legs"):
				_leg(k, delta)
	elif seated and not skip.has("legs"):
		var held: Array[Transform3D] = _where_hands_are()
		_sat(delta)
		_keep_hold(held, busy)
		for k: int in 2:
			_seated_leg(k, delta)
	if skip.has("arms"):
		return
	own.place(_figure)
	# Her arms take turns at looking for their places. How they get there is smooth in any case.
	_turn = 1 - _turn
	# The one further out goes over the other. They change places only when it is plain.
	var middle: Vector3 = _body.at(&"spine2")
	var out: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
	for k: int in 2:
		out[k] = ((_body.palm_of(k) - middle) * Vector3(0.6, 0.0, 1.0)).length()
	# And hardly while they lie on each other, or hands that rub would climb over each other with every stroke.
	if out[1 - over] > out[over] + (0.12 if arms[over].lies.touching else 0.03):
		over = 1 - over
	for k: int in [1 - over, over]:
		_off_her(k, busy[k], delta)
		_arm(k, busy[k], 1.0 - against, delta)
		own.place(_figure, PersonSelf.ARM << k)

func _where_hands_are() -> Array[Transform3D]:
	return [Transform3D(Basis(_body.way(&"hand_l")), _body.hand_of(0)), Transform3D(Basis(_body.way(&"hand_r")), _body.hand_of(1))]

## Whatever she does with the rest of her, a hand that holds on does not come along.
func _keep_hold(held: Array[Transform3D], busy: PackedFloat32Array) -> void:
	for k: int in 2:
		var hold: float = smoothstep(0.1, 0.8, busy[k])
		if hold > 0.0 and held[k].origin.distance_squared_to(_body.hand_of(k)) > 1e-7:
			var way: Quaternion = _body.way(&"hand_l" if k == 0 else &"hand_r").slerp(held[k].basis.get_rotation_quaternion(), hold)
			var out: Vector3 = _body.at(&"forearm_l" if k == 0 else &"forearm_r") - _body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
			_body.reach_hand(k, held[k].origin, out, hold)
			_body.hold_way(k, way)

# --- Cloth and flesh --------------------------------------------------------------

## Lays what she wears, and the balls of her hands, against what they touch: tells their shaders where that is.
func press(meshes: Array[MeshInstance3D], delta: float) -> void:
	for f: Felt in felt:
		if f.now and (f.strength <= 0.0 or f.out.dot(f.next_out) > 0.8):
			var t: float = 1.0 if f.strength <= 0.0 else 1.0 - exp(-24.0 * delta)
			f.at = f.at.lerp(f.next_at, t)
			f.out = f.out.lerp(f.next_out, t).normalized()
			f.strength = minf(f.strength + 10.0 * delta, 1.0)
		else:
			# Off it, or round a corner to another side: that lets go first.
			f.strength = maxf(f.strength - 8.0 * delta, 0.0)
	for m: MeshInstance3D in meshes:
		if not ON.has(m.name) or m.mesh == null:
			continue
		var at: PackedVector4Array = PackedVector4Array()
		var out: PackedVector4Array = PackedVector4Array()
		for part: int in ON[m.name]:
			var f: Felt = felt[part]
			if f.strength > 0.0:
				at.append(Vector4(f.at.x, f.at.y, f.at.z, WIDE[part]))
				out.append(Vector4(f.out.x, f.out.y, f.out.z, f.strength))
		if at.is_empty() and not _pressed.get(m.name, false):
			continue
		_pressed[m.name] = not at.is_empty()
		var skin: ShaderMaterial = m.mesh.surface_get_material(0) as ShaderMaterial
		skin.set_shader_parameter(&"touches", at.size())
		at.resize(8)
		out.resize(8)
		skin.set_shader_parameter(&"touch_at", at)
		skin.set_shader_parameter(&"touch_out", out)

## Where a point of one of her meshes is once it is pressed. The same as give_way() in shaders/person/touch.gdshaderinc.
func pressed(mesh: StringName, v: Vector3) -> Vector3:
	for part: int in ON.get(mesh, []):
		var f: Felt = felt[part]
		if f.strength <= 0.0:
			continue
		var from: Vector3 = v - f.at
		var d: float = from.dot(f.out)
		if d > 0.02 or d < -PRESSED * 1.4:
			continue
		var near: float = smoothstep(WIDE[part], WIDE[part] * 0.7, (from - f.out * d).length()) * smoothstep(-PRESSED * 1.4, -PRESSED, d)
		v += f.out * (0.5 * (d + sqrt(d * d + 0.000016)) - d) * near * f.strength
	return v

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
func _in_way(shape: Shape3D, at: Transform3D, part: Part) -> Vector3:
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
	_met = met[best + 1]
	if part != Part.FOOT:
		felt[part].now = true
		felt[part].next_at = _met
		felt[part].next_out = out.normalized()
	return out

static func _as_way(turn: Vector3) -> Quaternion:
	return Quaternion(turn.normalized(), turn.length()) if turn.length_squared() > 1e-8 else Quaternion.IDENTITY

## A turn as its axis, as long as its angle, the short way round.
static func _as_turn(q: Quaternion) -> Vector3:
	if q.w < 0.0:
		q = -q
	return q.get_axis() * q.get_angle() if q.w < 0.9999999 else Vector3.ZERO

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
	var touching: Array[bool] = [false, false]
	for i: int in TRIES:
		var hips: Vector3 = _body.at(&"pelvis") + _off + Vector3(0.0, 0.0, -0.012)
		var by: Vector3 = _level(_in_way(_shapes[&"hips"], Transform3D(_figure.basis * Basis(_body.way(&"pelvis")), _figure * hips), Part.HIPS), hips)
		_off = (_off + by).limit_length(STAND_OFF * free)
		var chest: Vector3 = _body.at(&"spine3") + _off + _tip
		var over: Vector3 = _level(_in_way(_shapes[&"chest"], Transform3D(_figure.basis * Basis(_body.way(&"spine3")), _figure * chest), Part.CHEST), chest)
		_tip = (_tip + over).limit_length(STAND_OFF * free)
		touching[0] = touching[0] or by != Vector3.ZERO
		touching[1] = touching[1] or over != Vector3.ZERO
		if by.length_squared() + over.length_squared() < 1e-7:
			break
	if _off.length_squared() + _tip.length_squared() + _off_goes.at.length_squared() + _tip_goes.at.length_squared() < 1e-7:
		return
	_off = _off_goes.on(_off, _far, touching[0])
	_tip = _tip_goes.on(_tip, _far, touching[1])
	_body.shift(_off)
	_bow()
	for k: int in 2:
		var ankle: Vector3 = _body.ankle_of(k) - _off
		_body.reach_foot(k, ankle, _body.way(&"foot_l" if k == 0 else &"foot_r"))

## In a seat her hips stay where they are put. What she sits on presses into them, and she leans away from the rest.
func _sat(delta: float) -> void:
	_off = Vector3.ZERO
	_tip *= exp(-BACK * 0.5 * delta)
	_ask.collision_mask = TouchWorld.HARD
	var hips: Vector3 = _body.at(&"pelvis") + Vector3(0.0, -SAT, -0.012)
	if not cushioned:
		_in_way(_shapes[&"hips"], Transform3D(_figure.basis * Basis(_body.way(&"pelvis")), _figure * hips), Part.HIPS)
	var touching: bool = false
	for i: int in TRIES:
		var chest: Vector3 = _body.at(&"spine3") + _tip
		var by: Vector3 = _figure.basis.inverse() * _in_way(_shapes[&"chest"], Transform3D(_figure.basis * Basis(_body.way(&"spine3")), _figure * chest), Part.CHEST)
		if by.length_squared() < 1e-7:
			break
		# From over the edge of a table, back the way she sits.
		by = Vector3(by.x, 0.0, by.z) if absf(by.y) < by.length() * 0.7 else Vector3(0.0, 0.0, -0.02)
		_tip = (_tip + by).limit_length(STAND_OFF)
		touching = true
	_ask.collision_mask = TouchWorld.LAYER
	_tip = _tip_goes.on(_tip, _far, touching)
	_bow()

## Turns her above the hips by as much as her chest has to move, with her head up.
func _bow() -> void:
	if _tip.length_squared() < 1e-7:
		return
	# However far she is bent already.
	var spine: Vector3 = _body.at(&"spine3") - _body.at(&"spine1")
	var by: Vector3 = spine.cross(_tip) / spine.length_squared()
	var angle: float = minf(by.length(), 0.45)
	if angle < 1e-4:
		return
	_body.turn(&"spine1", Quaternion(by.normalized(), angle))
	_body.turn(&"neck", Quaternion(by.normalized(), -0.7 * angle))

## What a push on her trunk comes to for someone who can only step aside, in figure space. From under a shelf or over the
## edge of something she goes back toward where the rest of her is.
func _level(push: Vector3, middle: Vector3) -> Vector3:
	if push == Vector3.ZERO:
		return push
	var by: Vector3 = _figure.basis.inverse() * push
	var flat: Vector3 = Vector3(by.x, 0.0, by.z)
	if flat.length() > by.length() * 0.6:
		return flat
	var clear: Vector3 = (middle - _back * _met) * Vector3(1.0, 0.0, 1.0)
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
	var a: float = _body.thigh()
	var b: float = _body.leg_length - a
	l.joint *= exp(-BACK * delta)
	# In the air it goes round or over what is in its way. On the ground it was put where there is room.
	var free: float = lifted[k]
	l.end *= exp(-9.0 * delta)
	if free > 0.0:
		var turned: Basis = _figure.basis * Basis(_body.way(StringName("foot" + s)))
		var at: Vector3 = _figure * _body.ankle_of(k) + _figure.basis * l.end
		var pushed: bool = false
		# Beyond a thin wall it would only be pushed further out: first back to the side her hip is on.
		var back: Vector3 = _past(hip, at, 0.05)
		if back != Vector3.ZERO:
			pushed = true
			at += back
		for i: int in TRIES:
			var by: Vector3 = _in_way(_boots[k], Transform3D(turned, at), Part.FOOT)
			if by.length_squared() < 1e-6:
				break
			pushed = true
			at += by
		l.end = l.end_goes.on((_back * at - _body.ankle_of(k)).limit_length(way_off), _far, pushed)
	else:
		l.end = l.end_goes.on(l.end, _far, false)
	if l.end.length_squared() * free > 1e-7:
		_body.reach_foot(k, _body.ankle_of(k) + l.end * free, _body.way(StringName("foot" + s)))
	var foot: Vector3 = _figure * _body.ankle_of(k)
	snagged[k] = Vector3.ZERO
	l.left *= exp(-20.0 * delta)
	var knee: Vector3 = _on_circle(meant + _figure.basis * l.joint, hip, foot, a, b)
	var left: Vector3 = Vector3.ZERO
	var touching: bool = false
	for i: int in TRIES:
		var by: Vector3 = _past(hip, knee, THIGH.y)
		var thigh: Vector3 = _in_way(_shapes[&"thigh"], _line(hip, knee + by), (Part.THIGH_L + k) as Part)
		# Nor does a thigh that hangs down go up out of a wall.
		if absf(thigh.y) > maxf(thigh.length() * 0.7, 0.03) and hip.y - knee.y > a * 0.6:
			thigh = _sideways(_shapes[&"thigh"], _line(hip, knee + by), thigh)
		by += thigh / clampf(_along / a, 0.4, 1.0)
		by += _shin_off(hip, knee + by, foot, (Part.CALF_L + k) as Part) / clampf(1.0 - _along / b, 0.4, 1.0)
		if by.length_squared() < 1e-7:
			left = Vector3.ZERO
			break
		touching = true
		var to: Vector3 = _on_circle(knee + by, hip, foot, a, b)
		# What going round could not do, her hips will have to.
		left = by - (to - knee)
		knee = to
	l.left = (left * Vector3(1.0, 0.0, 1.0)).limit_length(0.03)
	if free < 0.05:
		var boot: Vector3 = _in_way(_boots[k], Transform3D(_figure.basis * Basis(_body.way(StringName("foot" + s))), foot), Part.FOOT)
		var level: Vector3 = boot * Vector3(1.0, 0.0, 1.0)
		if boot.length() > 0.02 and level.length() <= boot.length() * 0.7:
			# On the edge of a stair or a ledge, and not to be lifted: it has to go beside it.
			level = _sideways(_boots[k], Transform3D(_figure.basis * Basis(_body.way(StringName("foot" + s))), foot), Vector3.ZERO)
		if level.length() > boot.length() * 0.7:
			snagged[k] = level
		elif touching:
			var shin: Vector3 = _shin_off(hip, knee, foot, Part.FOOT)
			snagged[k] = (shin / clampf(_along / b, 0.4, 1.0)).limit_length(0.12)
	var off: Vector3 = _figure.basis.inverse() * (knee - meant)
	l.joint = l.joint_goes.on(off, _far, touching)
	if l.joint.length_squared() > 1e-7:
		var ankle: Vector3 = _back * foot
		knee = _back * meant + l.joint
		var line: Vector3 = ankle - _body.at(StringName("thigh" + s))
		var out: Vector3 = knee - _body.at(StringName("thigh" + s))
		_body.reach_foot(k, ankle, _body.way(StringName("foot" + s)), 1.0, (out - line * out.dot(line) / line.length_squared()).normalized())

## The nearest way out of something without going up or down, or instead if there is none within a hand's breadth.
func _sideways(shape: Shape3D, at: Transform3D, instead: Vector3) -> Vector3:
	_ask.shape = shape
	for far: float in [0.03, 0.06, 0.10]:
		for i: int in 8:
			var by: Vector3 = Vector3(far, 0.0, 0.0).rotated(Vector3.UP, i * PI / 4.0)
			_ask.transform = at.translated(by)
			if _space.intersect_shape(_ask, 1).is_empty():
				return by
	return instead

## How far her shin has to go to be out of what it is in, and which way. Upright it stands on a foot, so that is never up or down:
## met by the edge of a low table from above, it goes back to the side her hip is on.
func _shin_off(hip: Vector3, knee: Vector3, foot: Vector3, part: Part) -> Vector3:
	var out: Vector3 = _in_way(_shapes[&"calf"], _line(knee, foot), part)
	if out == Vector3.ZERO or absf(out.y) < out.length() * 0.5 or absf(knee.y - foot.y) < knee.distance_to(foot) * 0.6:
		return out
	var there: float = clampf(_along, 0.0, knee.distance_to(foot))
	# A little below the edge, where there is a side to it.
	var at: Vector3 = knee.lerp(foot, clampf((there + 0.03) / knee.distance_to(foot), 0.0, 1.0))
	var back: Vector3 = _past(Vector3(hip.x, at.y, hip.z), at, CALF.y) * Vector3(1.0, 0.0, 1.0)
	if back != Vector3.ZERO:
		return back
	var away: Vector3 = (at - _met) * Vector3(1.0, 0.0, 1.0)
	return away.normalized() * maxf(CALF.y - away.length(), 0.0)

## A leg of hers in a seat. Her hips stay, and the foot and the knee look for a place that is clear: a shin on this side of
## a table, a thigh that bends over the edge of the seat and not through it. Once found it is kept, until she sits
## another way: she would not keep trying her feet somewhere else.
func _seated_leg(k: int, delta: float) -> void:
	var l: Limb = legs[k]
	var s: String = "_" + String(PersonBody.SIDES[k])
	var hip: Vector3 = _body.at(StringName("thigh" + s))
	var ankle: Vector3 = _body.ankle_of(k)
	if l.tried_from[0].distance_to(hip) > 0.010 or l.tried_from[1].distance_to(ankle) > 0.010:
		l.tried_from = [hip, ankle]
		_find_room(k)
	var t: float = 1.0 - exp(-9.0 * delta)
	l.joint = l.joint.lerp(l.room[0], t)
	l.end = l.end.lerp(l.room[1], t)
	if l.joint.length_squared() + l.end.length_squared() > 1e-7:
		var foot: Vector3 = ankle + l.end
		var line: Vector3 = foot - hip
		var out: Vector3 = _body.knee_of(k) + l.joint - hip
		_body.reach_foot(k, foot, _body.way(StringName("foot" + s)), 1.0, (out - line * out.dot(line) / line.length_squared()).normalized())
	# What she sits on presses into it.
	_ask.collision_mask = TouchWorld.HARD
	_in_way(_shapes[&"thigh"], _line(_figure * hip, _figure * _body.knee_of(k)), (Part.THIGH_L + k) as Part)
	if cushioned and felt[Part.THIGH_L + k].next_out.y > 0.3:
		felt[Part.THIGH_L + k].now = false
	_in_way(_shapes[&"calf"], _line(_figure * _body.knee_of(k), _figure * _body.ankle_of(k)), (Part.CALF_L + k) as Part)
	_ask.collision_mask = TouchWorld.LAYER

## Tries that leg, from where it was meant to be, until as little as can be of it is in anything.
func _find_room(k: int) -> void:
	var l: Limb = legs[k]
	var s: String = "_" + String(PersonBody.SIDES[k])
	var a: float = _body.thigh()
	var b: float = _body.leg_length - a
	var hip: Vector3 = _figure * _body.at(StringName("thigh" + s))
	var knee_meant: Vector3 = _figure * _body.knee_of(k)
	var foot_meant: Vector3 = _figure * _body.ankle_of(k)
	var way: Quaternion = _body.way(StringName("foot" + s))
	var turned: Basis = _figure.basis * Basis(way)
	var level: Vector3 = Vector3(1.0, 0.0, 1.0)
	var out: float = 1.0 if k == 0 else -1.0
	var least: float = INF
	# Where it is meant to be first, and if there it only gets from one side of a table leg into the other, from beside it.
	for start: Vector3 in [Vector3.ZERO, Vector3(0.0, 0.0, -0.10), Vector3(out * 0.10, 0.0, 0.0), Vector3(-out * 0.09, 0.0, 0.0), Vector3(out * 0.07, 0.0, -0.18), Vector3(0.0, 0.0, 0.10),
			Vector3(0.0, 0.0, -0.20), Vector3(out * 0.16, 0.0, -0.08), Vector3(-out * 0.05, 0.0, -0.28), Vector3(out * 0.10, 0.0, -0.30)]:
		var foot: Vector3 = foot_meant + _figure.basis * start
		var knee: Vector3 = _on_circle(knee_meant, hip, foot, a, b)
		for i: int in 10:
			var step: Vector3 = _in_way(_boots[k], Transform3D(turned, foot), Part.FOOT)
			if soles != null:
				var off: float = soles.off_ground(_figure, soles.points(k, _back * (foot + step), way, 0.0))
				if is_finite(off) and off > 0.0:
					step.y += off
			var by: Vector3 = _past(hip, knee, THIGH.y)
			_ask.collision_mask = TouchWorld.HARD
			var thigh: Vector3 = _in_way(_shapes[&"thigh"], _line(hip, knee + by), Part.FOOT)
			_ask.collision_mask = TouchWorld.LAYER
			if thigh.y > thigh.length() * 0.6:
				# Near her hips that is what she sits on. Toward the knee it is an edge that her leg has to bend over.
				thigh = thigh.normalized() * maxf(thigh.length() - SAT, 0.0) * smoothstep(0.30, 0.65, _along / a)
			by += thigh / clampf(_along / a, 0.4, 1.0)
			var back: Vector3 = _past(knee + by, foot + step, CALF.y) * level
			var shin: Vector3 = _in_way(_shapes[&"calf"], _line(knee + by, foot + step + back), Part.FOOT)
			var down: float = clampf(_along / b, 0.0, 1.0)
			back += shin * level * down
			by += shin * (1.0 - down)
			var bad: float = step.length() + by.length() + back.length() + 0.03 * foot.distance_to(foot_meant) + 0.5 * maxf(foot.y - foot_meant.y - 0.05, 0.0)
			if bad < least:
				least = bad
				l.room = [_figure.basis.inverse() * (knee - knee_meant), _figure.basis.inverse() * (foot - foot_meant)]
			if step.length() + by.length() + back.length() < 0.002:
				return
			foot = foot_meant + (foot + (step + back).limit_length(0.06) * 0.9 - foot_meant).limit_length(0.36)
			# Beside a footstool, not up on it.
			foot.y = minf(foot.y, foot_meant.y + 0.08)
			var to: Vector3 = _on_circle(knee + by * 0.9, hip, foot, a, b)
			var left: float = (by - (to - knee)).y
			if left > 0.002 and hip.distance_to(foot) > (a + b) * 0.86:
				# Legs stretched out over the edge of a seat: nearer, and they bend over it.
				foot += ((hip - foot) * level).normalized() * minf(left * 1.5, 0.04)
				to = _on_circle(to, hip, foot, a, b)
			knee = to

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
	if _seated and busy < 0.1 and _stays(l, [wrist_meant, elbow_meant, wrist_meant + turn_meant * _body.reach_way(k) * 0.15]):
		for part: int in [Part.FORE_L + k, Part.PALM_L + k]:
			felt[part].now = felt[part].strength > 0.0
		_move_arm(k, l, elbow_meant, wrist_meant, busy, delta)
		return
	var keep: float = exp(-BACK * delta)
	l.joint *= keep
	l.end *= keep
	l.turned = Quaternion.IDENTITY.slerp(l.turned, keep)
	# A hand that holds something was fitted to it, and stays: whatever else is there, her elbow has to see to.
	var hold: float = smoothstep(0.1, 0.8, busy)
	var most: float = lerpf(0.60, gives[k], hold)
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
	var touching: bool = l.poked != Vector3.ZERO
	var clear: bool = not touching
	l.poked = Vector3.ZERO
	for i: int in TRIES:
		var moved: float = 0.0
		var by: Vector3 = _past(shoulder, elbow, UPPER.y)
		var close: Vector3 = _in_way(_shapes[&"upper"], _line(shoulder, elbow + by), (Part.UPPER_L + k) as Part)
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
		var push: Vector3 = _in_way(_shapes[&"fore"], _line(elbow, wrist + by), (Part.FORE_L + k) as Part)
		var t: float = clampf(_along / b, 0.0, 1.0)
		wrist += by + push / maxf(t, 0.4)
		elbow += push * (1.0 - t) * 0.6
		moved += by.length_squared() + push.length_squared()
		if by != Vector3.ZERO or push != Vector3.ZERO:
			wrist += _off_body(wrist, FORE.y * 0.8)
			if _seated and hold < 0.5 and not skip.has("self"):
				# An armrest may not press her arm into her lap either: it goes over.
				wrist += own.out_of(wrist, FORE.y, elbow + Vector3.UP * 0.2, k)
		# The hand gives at the wrist first.
		var way: Vector3 = turned * reach
		by = _past(wrist, wrist + way * 0.088, 0.012)
		by += _in_way(_hands[k], Transform3D(Basis(turned), wrist + by * 0.3), (Part.PALM_L + k) as Part)
		if by != Vector3.ZERO:
			turned = _wrist_gives(turned, way, by, hold)
			wrist += by * 0.55
			moved += by.length_squared()
		if most > 0.002 and most < 0.1:
			# Laid on something: up off it, and not down its side.
			var by_much: Vector3 = wrist - wrist_meant
			wrist = wrist_meant + Vector3.UP * (by_much.length() if by_much.y > -0.002 else 0.0)
		if (wrist - wrist_meant).length() > most:
			wrist = wrist_meant + (wrist - wrist_meant).limit_length(most)
		if most < 0.1:
			elbow = _on_circle(elbow, shoulder, wrist, a, b)
		else:
			wrist = elbow + (wrist - elbow).normalized() * b
		if moved < 1e-7:
			clear = true
			break
		touching = true
	if hold < 0.5 and not skip.has("self"):
		# What is beside her may not turn her fingers into her either. It gives way little by little, and what the arm goes on
		# from in the next frame knows nothing of it, or she would tremble.
		var deep: float = 0.0
		if touching:
			var eased: Quaternion = turned.slerp(turn_meant, l.hers)
			for f: int in [0, 1, 3]:
				deep = maxf(deep, own.out_of(wrist + eased * own.fingertip(k, f), 0.008, wrist + Vector3.UP * 0.2, k).length())
		if deep > 0.008 or deep == 0.0:
			l.hers = clampf(l.hers + (6.0 if deep > 0.008 else -1.5) * delta, 0.0, 1.0)
	if hold > 0.5:
		# But not so far round that her wrist would hurt.
		for i: int in 6:
			if (wrist - elbow).angle_to(turned * reach) < WRIST:
				break
			elbow = _on_circle(elbow.lerp(elbow_meant, 0.3), shoulder, wrist, a, b)
	var inverse: Basis = _figure.basis.inverse()
	l.joint = l.joint_goes.on(inverse * (elbow - elbow_meant) * free, _far, touching)
	l.end = l.end_goes.on(inverse * (wrist - wrist_meant) * free, _far * 1.4, touching)
	var turn: Quaternion = (spin.inverse() * turned * turn_meant.inverse() * spin).normalized()
	var by_turn: Vector3 = l.turn_goes.on(_as_turn(turn) * free, 0.25, touching, 0.006)
	l.turned = Quaternion(by_turn.normalized(), by_turn.length()) if by_turn.length_squared() > 1e-8 else Quaternion.IDENTITY
	# Clear of everything, or as clear as it will get.
	l.held = l.held or l.stayed > (FINDS if clear and touching else FINDS * 3)
	_move_arm(k, l, elbow_meant, wrist_meant, busy, delta)

func _move_arm(k: int, l: Limb, elbow_meant: Vector3, wrist_meant: Vector3, busy: float, delta: float) -> void:
	# While she stands or sits nothing comes at her fast. An arm that slips off an edge, or finds a better place, goes there
	# softly. Only what is seen of it does: the next frame looks on from where the arm would be.
	var rests: bool = (_seated or _still > 20) and busy < 0.1
	var gently: float = 0.0025 * pow(delta * 60.0, 2.0)
	l.joint_seen.follow(l.joint, _far, gently if rests else INF)
	l.end_seen.follow(l.end, _far * 1.4, gently if rests else INF)
	var joint: Vector3 = l.joint_seen.at
	var end: Vector3 = l.end_seen.at
	if joint.length_squared() + end.length_squared() > 1e-7 or absf(l.turned.w) < 0.99999:
		var from: Vector3 = _body.at(StringName("upperarm_" + PersonBody.SIDES[k]))
		var out: Vector3 = _back * elbow_meant + joint - from
		var h: int = _body.id[StringName("hand_" + PersonBody.SIDES[k])]
		var way: Quaternion = (l.turned.slerp(Quaternion.IDENTITY, l.hers) * _body.rot[h]).normalized()
		_body.reach_hand(k, _back * wrist_meant + end, out, 1.0, 0.0)
		_body.hold_way(k, way)

## Whether an arm that has found its place among the furniture is still meant to be where it was then. If it looked afresh each
## time she breathes, it would sink back and be pushed out again for ever.
func _stays(l: Limb, now: PackedVector3Array) -> bool:
	var moved: bool = l.stood.size() != now.size()
	for i: int in (0 if moved else now.size()):
		moved = moved or now[i].distance_squared_to(l.stood[i]) > STIRS * STIRS
	if moved:
		l.stood = now
		l.stayed = 0
		l.held = false
	l.stayed += 1
	return l.held

## A hand that is pushed bends at the wrist.
static func _wrist_gives(turned: Quaternion, way: Vector3, by: Vector3, hold: float) -> Quaternion:
	var bend: float = clampf(by.length() / 0.075, 0.0, 0.45) * (1.0 - hold)
	var axis: Vector3 = way.cross(by)
	return Quaternion(axis.normalized(), bend * axis.length() / by.length()) * turned if axis.length_squared() > 1e-9 else turned

## Her own body comes before the house: whatever of an arm is in the rest of her is laid on it. It looks from where the arm
## lies already, so a hand slides over her to the nearest place and does not hop from one side of something to the other
## because both would do. Now and then, and whenever that is not good enough, it looks afresh as well, and goes over there
## if that is plainly better.
func _off_her(k: int, busy: float, delta: float) -> void:
	var l: Lies = arms[k].lies
	if skip.has("self"):
		return
	var side: String = "_" + String(PersonBody.SIDES[k])
	if not _at_rest(k, l) and (_turn == k or l.place == null):
		if l.meant.distance_to(_body.hand_of(k)) > 0.12:
			l.place = null
		l.meant = _body.hand_of(k)
		var hold: bool = smoothstep(0.1, 0.8, busy) >= 0.5
		var was: Place = l.place
		var here: Place = _find_place(k, was, hold)
		l.since += 1
		if was != null and here.touching and (here.deep > 0.008 or l.since > AFRESH):
			l.since = 0
			var there: Place = _find_place(k, null, hold)
			if there.cost() < here.cost() - 0.02:
				here = there
		l.place = here
		l.touching = here.touching
		l.end = here.end
		l.joint = here.joint
		l.turn = here.turn
		if here.touching and not hold:
			var spin: Quaternion = _figure.basis.get_rotation_quaternion()
			var turn_meant: Quaternion = spin * _body.way(StringName("hand" + side))
			var turned: Quaternion = spin * _as_way(here.turn) * spin.inverse() * turn_meant
			turned = _lay_down(k, _figure * (_body.hand_of(k) + here.end), turned, _others(k))
			l.turn = _as_turn((spin.inverse() * turned * turn_meant.inverse() * spin).normalized())
	else:
		for part: int in [Part.FORE_L + k, Part.PALM_L + k]:
			felt[part].now = felt[part].strength > 0.0
	# One that holds something was put exactly where it is.
	var free: float = 1.0 - smoothstep(0.1, 0.8, busy)
	var gently: float = GENTLY * lerpf(1.0, 0.08, l.lazy * free) * pow(delta * 60.0, 2.0)
	var joint: Vector3 = l.joint_goes.on(l.joint, _far, true, 0.0014, gently)
	var end: Vector3 = l.end_goes.on(l.end, _far, true, 0.0014, gently)
	var turn: Vector3 = l.turn_goes.on(l.turn, 0.25, true, 0.006, gently * 6.0)
	end *= free
	turn *= free
	l.elbow = Vector3.ZERO
	if end.length_squared() + joint.length_squared() + turn.length_squared() * 0.01 > 1e-7:
		var way: Quaternion = _as_way(turn) * _body.way(StringName("hand" + side))
		var elbow: Vector3 = _body.at(StringName("forearm" + side))
		var bent: Vector3 = elbow + joint - _body.at(StringName("upperarm" + side))
		_body.reach_hand(k, _body.hand_of(k) + end, bent, 1.0, 0.0)
		_body.hold_way(k, way.normalized())
		l.elbow = _body.at(StringName("forearm" + side)) - elbow
		own.place(_figure, PersonSelf.ARM << k)

## Looks for a place where an arm is clear of the rest of her: the hand first, as near as can be to where it was meant to be,
## then her elbow swings round until the forearm is clear as well. was: where it lies already. hold: the hand can't move.
func _find_place(k: int, was: Place, hold: bool) -> Place:
	var out: Place = Place.new()
	var side: String = "_" + String(PersonBody.SIDES[k])
	var spin: Quaternion = _figure.basis.get_rotation_quaternion()
	var shoulder: Vector3 = _figure * _body.at(StringName("upperarm" + side))
	var elbow_meant: Vector3 = _figure * _body.at(StringName("forearm" + side))
	var wrist_meant: Vector3 = _figure * _body.hand_of(k)
	var turn_meant: Quaternion = spin * _body.way(StringName("hand" + side))
	var a: float = _body.upper_arm()
	var b: float = _body.arm_length - a
	var reach: Vector3 = _body.reach_way(k)
	var squashed: float = SQUASHED if _seated else 0.0
	# Her other hand and forearm are not in the way: this one lies on them with its palm. So it goes off them the way of its
	# back, up from a hand in her lap and apart when palm is against palm, and not out at the side.
	var under: int = _others(k) & ~PersonSelf.BODY & ~(PersonSelf.UPPER * 3)
	var others: int = _others(k) & ~under
	var wrist: Vector3 = wrist_meant
	var elbow: Vector3 = elbow_meant
	var turned: Quaternion = turn_meant
	if was != null:
		wrist += _figure.basis * was.end * SLIDES
		turned = spin * _as_way(was.turn * SLIDES) * spin.inverse() * turn_meant
		out.swung = was.swung
	for i: int in LAYS:
		var moved: float = 0.0
		out.deep = 0.0
		if not hold:
			var by: Vector3 = own.out_of(wrist, FORE.y - squashed, elbow, k)
			var palm: Vector3 = own.out_of(wrist + turned * reach * 0.075, 0.018, elbow, k)
			by = palm if palm.length_squared() > by.length_squared() else by
			wrist += by
			moved += by.length_squared()
			var flat: Vector3 = _in_her((_soft_hands if _seated else _own_hands)[k], Transform3D(Basis(turned), wrist), others, Part.FOOT)
			if flat != Vector3.ZERO:
				turned = _wrist_gives(turned, turned * reach, flat, 0.0)
				wrist += flat * 0.7
				moved += flat.length_squared()
			# Fingers that point into her: the hand turns until they lie along her instead.
			var tips: Vector3 = Vector3.ZERO
			for f: int in [0, 1, 3]:
				var tip: Vector3 = own.out_of(wrist + turned * own.fingertip(k, f), 0.006, wrist, k)
				tips = tip if tip.length_squared() > tips.length_squared() else tips
			if tips != Vector3.ZERO:
				turned = _wrist_gives(turned, turned * reach, tips * 0.5, 0.0)
				wrist += tips * 0.45
				moved += tips.length_squared()
			var lift: float = 0.0
			if under != 0:
				var on_it: Vector3 = _in_her((_soft_hands if _seated else _own_hands)[k], Transform3D(Basis(turned), wrist), under, Part.FOOT)
				if on_it != Vector3.ZERO:
					var up: Vector3 = -(turned * _body.palm_rest(k)).normalized()
					var off: Vector3 = _figure.basis * (Vector3(0.0, 1.0, 0.25) if _seated else Vector3(0.0, 0.25, 1.0)).normalized()
					var lying: float = smoothstep(0.2, 0.6, up.dot(off))
					up = up.lerp(off, lying).normalized()
					# One that lies on the other comes up through it, even where the way out beneath it is shorter.
					if on_it.dot(up) < 0.0 and lying < 0.5:
						up = on_it.normalized()
					lift = minf(on_it.length() / maxf(on_it.normalized().dot(up), 0.35), 0.03)
					wrist += up * lift
					moved += lift * lift
			out.deep = maxf(maxf(by.length(), flat.length()), maxf(tips.length(), lift))
		var from: Vector3 = (wrist - shoulder).limit_length((a + b) * 0.995)
		wrist = shoulder + from
		elbow = _on_circle(elbow_meant, shoulder, wrist, a, b)
		var sleeve: Vector3 = _swing(k, out, i == 0, shoulder, elbow, wrist, others | under)
		elbow = shoulder + (elbow - shoulder).rotated(from.normalized(), out.swung)
		out.deep = maxf(out.deep, sleeve.length())
		if not hold and sleeve != Vector3.ZERO:
			wrist += sleeve / maxf(clampf(_along / b, 0.0, 1.0), 0.5)
			moved += sleeve.length_squared()
		out.touching = out.touching or moved > 1e-7 or absf(out.swung) > 0.01
		if moved < 1e-6:
			break
	if hold:
		# But not so far round that her wrist would hurt.
		for i: int in 6:
			if (wrist - elbow).angle_to(turned * reach) < WRIST:
				break
			elbow = _on_circle(elbow.lerp(elbow_meant, 0.3), shoulder, wrist, a, b)
	var inverse: Basis = _figure.basis.inverse()
	out.end = inverse * (wrist - wrist_meant)
	out.joint = inverse * (_on_circle(elbow, shoulder, wrist, a, b) - elbow_meant)
	out.turn = _as_turn((spin.inverse() * turned * turn_meant.inverse() * spin).normalized())
	return out

## Swings an elbow round the line from shoulder to wrist until the forearm is as clear of her as it can be, and no further
## than that takes. Says what is left to get out of. all: look all the way round, and not only where it is.
func _swing(k: int, l: Place, all: bool, shoulder: Vector3, elbow: Vector3, wrist: Vector3, others: int) -> Vector3:
	var sleeve: Shape3D = _shapes[&"sleeve" if _seated else &"fore"]
	var axis: Vector3 = (wrist - shoulder).normalized()
	if all:
		var least: float = INF
		var was: float = l.swung
		for try: float in SWINGS:
			var by: Vector3 = _in_her(sleeve, _line(shoulder + (elbow - shoulder).rotated(axis, try), wrist), others, Part.FOOT)
			var cost: float = by.length() + absf(try) * 0.012 + absf(try - was) * 0.006
			if cost < least:
				least = cost
				l.swung = try
			if try == 0.0 and by == Vector3.ZERO:
				break
	return _in_her(sleeve, _line(shoulder + (elbow - shoulder).rotated(axis, l.swung), wrist), others, (Part.FORE_L + k) as Part)

## Whether an arm that lies on her has found its place and nothing has moved since.
func _at_rest(k: int, l: Lies) -> bool:
	var s: String = "_" + String(PersonBody.SIDES[k])
	var spin: Quaternion = _figure.basis.get_rotation_quaternion()
	var now: PackedVector3Array = PackedVector3Array([_body.hand_of(k), _body.at(StringName("forearm" + s)),
		_body.hand_of(k) + _body.way(StringName("hand" + s)) * _body.reach_way(k) * 0.15, _body.at(&"pelvis"), _body.at(&"spine3"), _body.at(&"neck2"),
		_body.knee_of(0), _body.knee_of(1), _figure.origin, _figure.origin + spin * Vector3.BACK * 0.3])
	if k == over:
		now.append(_body.hand_of(1 - k))
		now.append(_body.at(&"forearm_r" if k == 0 else &"forearm_l"))
		# Its fingers settle last.
		for f: int in 4:
			now.append(_body.hand_of(1 - k) + _body.way(&"hand_r" if k == 0 else &"hand_l") * own.fingertip(1 - k, f))
	var moved: bool = now.size() != l.looked.size()
	for i: int in (0 if moved else now.size()):
		if now[i].distance_squared_to(l.looked[i]) > STIRS * STIRS:
			# Two hands that lie on each other each settle by the other. After a while that is close enough.
			moved = moved or i < now.size() - 4 or k != over or l.quiet < SETTLES
			l.quiet = 0 if i < now.size() - 4 or k != over else l.quiet
	l.quiet += 1
	l.lazy = 1.0 if l.still > FINDS * 2 and l.touching else move_toward(l.lazy, 0.0, now[0].distance_to(l.wrist_was) / 0.03) if l.wrist_was.is_finite() else 0.0
	l.wrist_was = now[0]
	if moved:
		l.looked = now
		l.still = 0
	else:
		l.still += 1
	# Not before it is clear, or as clear as it will ever be.
	return l.still > FINDS * 2 and (l.place == null or l.place.deep < 0.006 or l.still > FINDS * 6)

## A sleeve holds a wrist up off what the forearm lies on. The hand sinks from it until the palm or a finger is down.
func _lay_down(k: int, wrist: Vector3, turned: Quaternion, others: int) -> Quaternion:
	var palm: Vector3 = turned * _body.palm_rest(k)
	var reach: Vector3 = turned * _body.reach_way(k)
	var by: float = INF
	for far: float in [0.055, 0.095, 0.150]:
		_own_ray.from = wrist + reach * far
		_own_ray.to = _own_ray.from + palm * (0.012 + 0.05)
		_own_ray.collision_mask = others
		var hit: Dictionary = own.space.intersect_ray(_own_ray)
		if not hit.is_empty():
			by = minf(by, (_own_ray.from.distance_to(hit["position"]) - 0.014) / far)
	if by == INF or by < 0.01:
		return turned
	var axis: Vector3 = reach.cross(palm).normalized()
	return Quaternion(axis, minf(by, 0.12)) * turned

## What of her a hand and forearm feel: all but the arm they belong to. Of the two arms only the one that lies over the other
## goes round it, or both would.
func _others(k: int) -> int:
	return PersonSelf.BODY | ((PersonSelf.UPPER if k != over else PersonSelf.ARM) << (1 - k))

## As _in_way, for what is in the rest of her.
func _in_her(shape: Shape3D, at: Transform3D, others: int, part: Part) -> Vector3:
	var house: PhysicsDirectSpaceState3D = _space
	_space = own.space
	_ask.collision_mask = others
	var by: Vector3 = _in_way(shape, at, part)
	_ask.collision_mask = TouchWorld.LAYER
	_space = house
	return by

# --- Fingers ----------------------------------------------------------------------

## Each finger finds out for itself what is there, after the hand has come to where it will be. From the knuckle outward,
## each joint folds or opens until the next is on the same side as it is, with room for its skin. And in a hand that lies
## on something, a finger that does not touch it yet goes down until it does. So a hand on a cushion, a stone wall and the
## edge of a table are three different hands, and none of them was ever posed.
func fingers(delta: float, busy: PackedFloat32Array) -> void:
	if not on or skip.has("fingers") or TouchWorld.current == null or _space == null:
		return
	for k: int in [1 - over, over]:
		var l: Limb = arms[k]
		_ask.shape = _ball
		_ask.transform = Transform3D(Basis.IDENTITY, _figure * (_body.palm_of(k) + _body.way(&"hand_l" if k == 0 else &"hand_r") * _body.reach_way(k) * 0.03))
		_near_house = not _space.collide_shape(_ask, 1).is_empty()
		_near_own = false
		if not skip.has("self") and busy[k] < 0.3:
			# Fingers feel both ways: those underneath fold away from the hand on top.
			_ask.collision_mask = PersonSelf.BODY | (PersonSelf.ARM << (1 - k))
			_near_own = not own.space.collide_shape(_ask, 1).is_empty()
			_own_ray.collision_mask = _ask.collision_mask
			_ask.collision_mask = TouchWorld.LAYER
		var near: bool = _near_house or _near_own
		if (l.lies.touching or arms[1 - k].lies.touching) and mini(l.lies.still, arms[1 - k].lies.still) > FINDS * 4:
			# The hand has been lying there a while, and so have they.
			for f: int in 5:
				_finger(k, f, false, false, busy[k], 0.0)
			own.place(_figure, PersonSelf.HAND << k, true)
			continue
		if not near:
			l.rests.fill(0)
			var most: float = 0.0
			for i: int in 15:
				l.bends[i] *= exp(-9.0 * delta)
				most = maxf(most, absf(l.bends[i]))
			if most < 0.002:
				l.bends.fill(0.0)
				own.place(_figure, PersonSelf.HAND << k, true)
				continue
		# It lies on something, or holds it.
		var lies: bool = near and (busy[k] > 0.3 or lays[k] > 0.5 or l.lies.touching or l.end.length() > 0.002 or absf(l.turned.w) < 0.9999)
		if not _near_house and _turn != k:
			# Against herself her hands take turns too.
			for f: int in 5:
				_finger(k, f, false, false, busy[k], 0.0)
			own.place(_figure, PersonSelf.HAND << k, true)
			continue
		var since: float = delta if _near_house else delta * 2.0
		for f: int in 5:
			# Most of the time only one or two of them are near the rest of her.
			var by_her: bool = _near_own and (_near_house or _by_her(k, f))
			_finger(k, f, _near_house or by_her, lies, busy[k], since)
		own.place(_figure, PersonSelf.HAND << k, true)

## Whether there is any of the rest of her close to a finger.
func _by_her(k: int, f: int) -> bool:
	_ask.shape = _finger_ball
	_ask.transform = Transform3D(Basis.IDENTITY, _figure * _body.pos[_body.finger_bone(k, f, 1)])
	_ask.collision_mask = _own_ray.collision_mask
	var met: bool = not own.space.collide_shape(_ask, 1).is_empty()
	_ask.collision_mask = TouchWorld.LAYER
	return met

func _finger(k: int, f: int, near: bool, lies: bool, busy: float, delta: float) -> void:
	var l: Limb = arms[k]
	var spin: Basis = _figure.basis
	var carried: Quaternion = Quaternion.IDENTITY
	var rested: bool = l.rests[f] == 1
	var keep: float = exp(-(1.5 if rested and (lies or _near_own) else 9.0) * delta)
	# A finger that holds on already is about right.
	var most: float = lerpf(1.2, 0.30, busy)
	var closer: float = lerpf(1.2, 0.03, busy)
	if _near_own and not _near_house:
		most = minf(most, 0.5)
	if _near_own and k != over:
		# Under her other hand they give a little. The one on top does the rest.
		most = minf(most, 0.25)
		closer = minf(closer, 0.35)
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
			var quick: float = (22.0 if _near_house else lerpf(5.0, 1.2, l.lies.lazy)) * delta
			bend = clampf(bend, was - quick, was + quick)
		l.bends[n] = bend
		var turn: Quaternion = Quaternion(axis.normalized(), bend)
		_body.rot[i] = (turn * _body.rot[i]).normalized()
		carried = turn * carried
	if delta == 0.0:
		return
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
var _is_her: bool = false

## How far one part of a finger has to fold (more than 0) or open to be clear, by what is there. way: along it; pad: out of
## the side it touches with.
func _bent(from: Vector3, way: Vector3, pad: Vector3, long: float, thick: float, last: bool) -> float:
	_poke = Vector3.ZERO
	_ray.from = from
	_ray.to = from + way * (long - (0.0 if last else 0.001))
	var hit: Dictionary = _first()
	if not hit.is_empty():
		var n: Vector3 = hit["normal"]
		var deep: float = thick * 0.8 - (_ray.to - (hit["position"] as Vector3)).dot(n)
		var side: float = n.dot(pad)
		# Straight on into something, a finger folds.
		var turn: float = maxf(absf(side), 0.3) * (-1.0 if side < -0.12 else 1.0)
		# In the way of a hand is only what is in the house. Off herself it has been laid already.
		_poke = n * deep * 0.5 if not _is_her else Vector3.ZERO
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

## The first thing on the way of a finger, in the house or of her.
func _first() -> Dictionary:
	_is_her = false
	var hit: Dictionary = _space.intersect_ray(_ray) if _near_house else {}
	if _near_own:
		_own_ray.from = _ray.from
		_own_ray.to = _ray.to
		var other: Dictionary = own.space.intersect_ray(_own_ray)
		if hit.is_empty() or not other.is_empty() and _ray.from.distance_squared_to(other["position"]) < _ray.from.distance_squared_to(hit["position"]):
			_is_her = not other.is_empty()
			return other
	return hit

func _gap(from: Vector3, way: Vector3, far: float) -> float:
	_ray.from = from
	_ray.to = from + way * far
	var hit: Dictionary = _first()
	return far if hit.is_empty() else from.distance_to(hit["position"])
