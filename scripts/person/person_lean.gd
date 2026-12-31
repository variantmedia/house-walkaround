class_name PersonLean
extends RefCounted
## Puts her weight on the house. Given an edge or an upright from contacts.res, works out which way to lean on it from
## how high it is and which way she already faces, where her feet go, and then how far to bend so that what touches it
## just touches it. No pose here was drawn by hand; a new counter at a new height gets a new lean.
##
## Lengths are in figure space: her feet at the origin, facing +Z, her left +X.

enum Way { FOREARMS, HANDS, BACK, ONE, SHOULDER }

## From the middle of a bone down to the thing her sleeve is pressed against: at the elbow, half way down the forearm,
## and at the wrist. The wool gives by most of a centimetre.
const ELBOW: float = 0.066
const FOREARM: float = 0.066
const WRIST: float = 0.048
## How far past an edge the ball of her hand goes, so that her cuff stays outside it, and how much the hand slopes.
const PAST: float = 0.038
const SLOPE: float = 0.30
## From the shoulder joint and from the elbow of a folded arm to the outside of the sleeve.
const DELTOID: float = 0.072
const FOLDED_ELBOW: float = 0.056
## The finer version of her has closer sleeves: how much less wool there is on them.
const CLOSER: float = 0.011
## From the pelvis to the back of her jumper.
const BEHIND: float = 0.148
const HIPS: float = 0.885
const WAIST: float = 0.074
const TRUNK: float = 0.371
## Loosely straight: an upper arm that props her, as a part of its length.
const PROP: float = 0.93

class Plan:
	var way: Way
	## Where it touches, on the thing, and which way is out from it.
	var at: Vector3
	var out: Vector3
	var deep: float = 0.0
	var spot: Vector3
	var yaw: float = 0.0
	## Which hand (ONE), or which side is to the wall (SHOULDER).
	var side: int = 0
	var bow: float = 0.0
	## How the thing goes on past her knuckles.
	var shape: PackedFloat32Array = PackedFloat32Array()
	## Which hands have somewhere to go.
	var hands: Array[bool] = [true, true]

## What to take off the lengths above for the sleeves she has on.
var trim: float = 0.0

var _body: PersonBody
var _grips: PersonGrip

## How much further out her folded arms put the elbow on that side than the pose has it, because they lie on her and not in her.
var elbow_out: float = 0.0

func _init(body: PersonBody, grips: PersonGrip) -> void:
	_body = body
	_grips = grips

# --- Which way --------------------------------------------------------------------

## Every way she could lean on an edge, facing as she does. feet: the height of the floor she stands on.
func on_edge(r: Dictionary, facing: float, feet: float) -> Array[Plan]:
	var list: Array[Plan] = []
	var at: Vector3 = r["at"]
	var out: Vector3 = r["out"]
	var high: float = at.y - feet
	var deep: float = r["deep"]
	var run: PackedFloat32Array = PackedFloat32Array([r["left"], r["right"]])
	var into: float = atan2(out.x, out.z)
	var off: float = absf(wrapf(into - facing, -PI, PI))
	var kind: StringName = r["kind"]
	var firm: bool = kind != &"back"
	if firm and off < 1.0 and high > 0.93 and high < 1.13 and deep > 0.05 and is_finite(float(r["prop"])) and float(r["room"]) > 0.12:
		list.append(_square(Way.FOREARMS, r, into, high, 0.0))
	if firm and off < 1.0 and high > 0.78 and high <= 0.95 and deep > 0.09 and _hand_place(r)["clear"] and run[0] + run[1] > 0.54 and float(r["room"]) > 0.02:
		list.append(_square(Way.HANDS, r, into, high, 0.265))
	if firm and off > PI - 1.0 and high > 0.79 and high < 0.97 and deep > 0.09 and minf(run[0], run[1]) > 0.17:
		var p: Plan = _square(Way.BACK, r, into + PI, high, 0.0)
		# Her left is the edge's right when she has her back to it.
		var clear: bool = _hand_place(r)["clear"]
		p.hands = [clear and run[1] > 0.47, clear and run[0] > 0.47]
		list.append(p)
	var hand: Dictionary = _hand_place(r)
	if high > 0.72 and high < 1.08 and off < 2.0 and hand["clear"] and float(r["beside"]) < 0.012:
		var p: Plan = Plan.new()
		p.way = Way.ONE
		p.out = out
		p.deep = deep
		p.at = hand["at"]
		p.shape = hand["shape"]
		# As she stands, more or less, but never with her back to it.
		var turn: float = wrapf(facing - into, -PI, PI)
		# Something high she has to face, or her elbow would be over it.
		var most: float = lerpf(1.35, 0.50, clampf((high - 0.88) / 0.12, 0.0, 1.0))
		turn = clampf(turn, -most, most)
		if absf(turn) < 0.35:
			turn = 0.35 * (signf(turn) if turn != 0.0 else 1.0)
		p.yaw = wrapf(into + turn, -PI, PI)
		# Turned to her left of it, it lies to her right.
		p.side = 1 if turn > 0.0 else 0
		var s: float = 1.0 if p.side == 0 else -1.0
		p.bow = 0.05 + 0.53 * clampf((0.92 - high) / 0.2, 0.0, 1.0)
		p.spot = p.at - _turned(p.yaw) * Vector3(s * 0.31, 0.0, 0.20 + 0.25 * p.bow)
		if float(r["elbow_left" if p.side == 0 else "elbow_right"]) < 0.03:
			list.append(p)
	for p: Plan in list:
		p.spot.y = feet
	return list

## need: how much clear edge she must have each side of her. She goes along it until she has that.
func _square(way: Way, r: Dictionary, yaw: float, high: float, need: float) -> Plan:
	var p: Plan = Plan.new()
	p.way = way
	p.at = r["at"]
	p.out = r["out"]
	p.deep = r["deep"]
	var left: Vector3 = -Vector3.UP.cross(p.out)
	p.at += left * (maxf(need - float(r["right"]), 0.0) - maxf(need - float(r["left"]), 0.0))
	if way == Way.FOREARMS:
		p.at += left * float(r["prop"])
	if way == Way.HANDS:
		p.shape = _hand_place(r)["shape"]
	p.yaw = wrapf(yaw, -PI, PI)
	var far: float
	match way:
		Way.FOREARMS:
			p.bow = _bow_for(high + ELBOW - trim + _body.upper_arm() * PROP, 0.10)
			var c: float = clampf((_shoulder(p.bow).y - high - ELBOW + trim) / _body.upper_arm(), 0.2, 0.99)
			var elbow: float = _shoulder(p.bow).z + _body.upper_arm() * sqrt(1.0 - c * c)
			# On something deep her elbows are just over the edge; a rail crosses under the middle of the forearm.
			far = elbow - 0.030 if p.deep > 0.15 else elbow + 0.105 - p.deep * 0.5
		Way.HANDS:
			p.bow = _bow_for(high + 0.018 + _body.arm_length * 0.93, 0.13)
			far = _shoulder(p.bow).z + 0.150
		Way.BACK:
			p.bow = -0.05
			far = -(0.10 + BEHIND)
	p.spot = p.at + p.out * absf(far)
	return p

## A shoulder against an upright. It can be either one.
func on_jamb(j: Dictionary, facing: float, feet: float) -> Plan:
	if float(j["face"]) < -0.02 or absf((j["at"] as Vector3).y - feet) > 0.05:
		return null
	var p: Plan = Plan.new()
	p.way = Way.SHOULDER
	p.out = j["out"]
	p.at = (j["at"] as Vector3) + p.out * float(j["face"])
	var out_yaw: float = atan2(-p.out.x, -p.out.z)
	# With the wall on her left she looks along it one way, on her right the other.
	var left: float = wrapf(out_yaw + PI * 0.5, -PI, PI)
	p.side = 0 if (_turned(left) * Vector3.RIGHT).dot(p.out) < 0.0 else 1
	p.yaw = left
	if absf(wrapf(left - facing, -PI, PI)) > PI * 0.5:
		p.yaw = wrapf(left + PI, -PI, PI)
		p.side = 1 - p.side
	p.spot = p.at + p.out * 0.385
	p.spot.y = feet
	return p

## Where the ball of her hand goes on an edge, how the thing goes on from there, and whether anything is in the way.
static func _hand_place(r: Dictionary) -> Dictionary:
	var shape: PackedFloat32Array = r["shape"]
	# Where it begins, on her side: a chair back can be as thick as her palm and rounded.
	var edge: int = Contacts.SHAPE_AT
	while edge > 0 and shape[edge - 1] > -0.020:
		edge -= 1
	var past: int = 0
	while past < 2 and shape[edge + past + 1] > -0.020:
		past += 1
	var ball: int = edge + past
	var on: PackedFloat32Array = PackedFloat32Array()
	# A lip on her side of it would be under the heel of her hand.
	var clear: bool = shape[edge] < shape[ball] + 0.012
	for i: int in range(ball, mini(ball + 8, shape.size())):
		on.append(shape[i] - shape[ball])
		clear = clear and on[-1] < 0.010
	return {"at": (r["at"] as Vector3) - (r["out"] as Vector3) * (ball - Contacts.SHAPE_AT) * Contacts.SHAPE_STEP + Vector3.UP * shape[ball], "shape": on, "clear": clear}

static func _turned(yaw: float) -> Basis:
	return Basis(Vector3.UP, yaw + PI)

# --- How far ----------------------------------------------------------------------

func _shoulder(bow: float) -> Vector3:
	return Vector3(0.0, HIPS - 0.02 * bow + WAIST * cos(bow * 0.7) + TRUNK * cos(bow), -_back(bow) + WAIST * sin(bow * 0.7) + TRUNK * sin(bow))

## How high her hips are in it.
func tall(p: Plan) -> float:
	return HIPS - 0.02 * p.bow if p.bow > 0.0 else HIPS + 0.01

static func _back(bow: float) -> float:
	return 0.02 + 0.17 * bow

func _bow_for(shoulder: float, least: float) -> float:
	var bow: float = least
	while bow < 0.95 and _shoulder(bow).y > shoulder:
		bow += 0.01
	return bow

# --- Leaning ----------------------------------------------------------------------

## Bends her to it. w: 0 upright to 1 leaning. local: where it touches, in figure space. sway: a little give, to and fro.
func bend(p: Plan, w: float, local: Vector3, sway: float) -> void:
	var s: float = 1.0 if p.side == 0 else -1.0
	if p.way == Way.FOREARMS or p.way == Way.HANDS or p.way == Way.BACK:
		# Both arms carry her, so most of what her hips had gone to one side comes back.
		_body.shift(Vector3(-_body.at(&"pelvis").x * 0.75 * w, 0.0, 0.0))
	match p.way:
		Way.FOREARMS, Way.HANDS, Way.ONE:
			var bow: float = (p.bow + sway * 0.6) * w
			_body.shift(Vector3(0.0, 0.0, -_back(p.bow) * w - 0.17 * sway * 0.6 * w))
			_body.turn(&"pelvis", Quaternion(Vector3.RIGHT, bow * 0.70))
			_body.turn(&"spine1", Quaternion(Vector3.RIGHT, bow * 0.30))
			_nod(-0.55 * bow)
			if p.way == Way.ONE:
				_body.turn(&"spine1", Quaternion(Vector3.BACK, -s * 0.05 * w))
				_body.turn(&"spine3", Quaternion(Vector3.BACK, -s * 0.05 * w))
			elif p.way == Way.FOREARMS:
				# Propped on her elbows her back sags between her shoulders, which the rail levels.
				_body.turn(&"spine3", Quaternion(Vector3.RIGHT, -0.10 * w))
			if p.way != Way.ONE:
				var across: Vector3 = _body.at(&"upperarm_l") - _body.at(&"upperarm_r")
				_body.turn(&"spine2", Quaternion(Vector3.BACK, -atan2(across.y, across.x) * 0.8 * w))
		Way.BACK:
			_body.turn(&"spine1", Quaternion(Vector3.RIGHT, (-0.07 + sway * 0.5) * w))
			_body.turn(&"spine3", Quaternion(Vector3.RIGHT, 0.09 * w))
			var to: float = local.z + BEHIND - _body.at(&"pelvis").z
			_body.shift(Vector3(0.0, 0.0, clampf(to, -0.16, 0.10) * w))
		Way.SHOULDER:
			_body.turn(&"pelvis", Quaternion(Vector3.BACK, -s * (0.125 + sway * 0.3) * w))
			_body.turn(&"spine2", Quaternion(Vector3.BACK, -s * 0.035 * w))
			_nod(0.0, s * 0.13 * w)
			# Whichever is furthest out meets the wall.
			var l: bool = p.side == 0
			var out: float = maxf(_body.at(&"upperarm_l" if l else &"upperarm_r").x * s + DELTOID - trim * 0.5, _body.at(&"forearm_l" if l else &"forearm_r").x * s + elbow_out + FOLDED_ELBOW - trim * 0.5)
			_body.shift(Vector3(s * clampf(local.x * s - out, -0.12, 0.18) * w, 0.0, 0.0))

func _nod(pitch: float, roll: float = 0.0) -> void:
	for part: Array in [[&"neck", 0.35], [&"neck2", 0.25], [&"head", 0.40]]:
		_body.turn(part[0], Quaternion(Vector3.RIGHT, pitch * float(part[1])) * Quaternion(Vector3.BACK, roll * float(part[1])))

## Brings her arms to rest on it. out and along are the edge's, in figure space.
func rest_arms(p: Plan, w: float, local: Vector3, out: Vector3) -> void:
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		match p.way:
			Way.FOREARMS:
				_forearm(k, side, p, w, local)
			Way.HANDS:
				var fingers: Vector3 = Vector3(-side * 0.16, 0.0, 1.0)
				# The ball of her hand is on the edge, and her wrist outside it.
				_palm(k, Vector3(side * 0.205, local.y, local.z + PAST), fingers, w, Vector3(side * 0.75, 0.0, -0.65), SLOPE, p.shape)
			Way.BACK:
				if p.hands[k]:
					# As far out as leaves her arm loosely straight.
					var from: Vector3 = _body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
					var down: float = from.y - local.y - 0.045
					var back: float = from.z - local.z + 0.050
					var wide: float = sqrt(maxf(pow(_body.arm_length * 0.94, 2.0) - down * down - back * back, 0.0))
					_palm(k, Vector3(side * clampf(from.x * side + wide + 0.075, 0.28, 0.42), local.y, local.z - 0.050), Vector3(side, 0.0, -0.30), w, Vector3(side * 0.25, -0.3, -1.0), 0.36, PackedFloat32Array())
			Way.ONE:
				if k == p.side:
					var shoulder: Vector3 = _body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
					var way: Vector3 = ((local - shoulder) * Vector3(1.0, 0.0, 1.0)).normalized()
					# Across the thing rather than along it, so that her fingers hang over the far side.
					way = (way * 0.6 - out).normalized()
					_palm(k, local, way, w, Vector3(side * 0.8, -0.3, -0.6), SLOPE, p.shape)

## Lays a hand on something level.
func _palm(k: int, at: Vector3, fingers: Vector3, w: float, elbow: Vector3, slope: float, shape: PackedFloat32Array) -> void:
	fingers = fingers.normalized() + Vector3.DOWN * slope
	_body.take(k, _grips.laid(k, slope, shape), at, _body.hand_turn(k, fingers, Vector3.DOWN), elbow, w, w)

func _forearm(k: int, side: float, p: Plan, w: float, local: Vector3) -> void:
	var shoulder: Vector3 = _body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
	var rail: bool = p.deep <= 0.15
	var upper: float = _body.upper_arm()
	var fore: float = _body.arm_length - upper
	var high: float = local.y - trim + (FOREARM if rail else ELBOW)
	var c: float = clampf((shoulder.y - high) / upper, 0.15, 0.995)
	var elbow: Vector3 = shoulder + Vector3(side * 0.22, 0.0, 0.975) * upper * sqrt(1.0 - c * c)
	elbow.y = shoulder.y - upper * c
	var ahead: Vector3 = Vector3(-side * 0.36, 0.0, 0.93).normalized()
	var fall: float = elbow.y - (local.y + WRIST - trim)
	if rail:
		# However far down it the rail crosses, the sleeve meets it there: it is thinner toward the cuff.
		var part: float = clampf((local.z - elbow.z) / (ahead.z * fore), 0.3, 1.0)
		fall = clampf((elbow.y - (local.y - trim + lerpf(ELBOW, WRIST + 0.004, part))) / part, -0.03, 0.03)
	var wrist: Vector3 = elbow + ahead * sqrt(maxf(fore * fore - fall * fall, 0.01)) - Vector3.UP * fall
	_body.reach_hand(k, wrist, elbow - (shoulder + wrist) * 0.5, w, 0.0)
	# Over a rail her hands hang from the wrist; on a bar they lie.
	var fingers: Vector3 = ahead + (Vector3(-side * 0.25, -0.62, 0.0) if rail else Vector3(-side * 0.30, -0.10, 0.0))
	_body.aim_hand(k, fingers, Vector3(-side * (0.45 if rail else 0.20), -1.0, 0.0), w)
	_body.curl[k] = lerpf(_body.curl[k], 0.42 if rail else 0.16, w)
	_body.thumb[k] = lerpf(_body.thumb[k], 0.25, w)

## Where each foot goes, as x, z and how far it turns out, for the gait. The leg with no weight on it is put
## somewhere idle: crossed over in front, or behind.
static func footing(p: Plan, crossed: bool) -> Array[Vector3]:
	var feet: Array[Vector3] = []
	match p.way:
		Way.FOREARMS, Way.HANDS:
			if crossed:
				feet = [Vector3(0.060, 0.03, 0.10), Vector3(0.005, -0.20, 0.05)]
			else:
				feet = [Vector3(0.085, 0.05, 0.12), Vector3(-0.115, -0.11, -0.30)]
		Way.BACK:
			if crossed:
				feet = [Vector3(0.035, 0.12, 0.10), Vector3(0.030, 0.27, 0.12)]
			else:
				feet = [Vector3(0.095, 0.13, 0.20), Vector3(-0.105, 0.20, -0.26)]
		Way.SHOULDER:
			# Out from the wall, the near one carrying her and the far one over it.
			var s: float = 1.0 if p.side == 0 else -1.0
			var near: Vector3 = Vector3(s * 0.015, 0.03, s * 0.10)
			var far: Vector3 = Vector3(s * 0.035, 0.185, s * 0.12) if crossed else Vector3(-s * 0.150, 0.09, -s * 0.30)
			feet = [near, far]
			if p.side == 1:
				feet.reverse()
	return feet
