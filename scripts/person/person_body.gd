class_name PersonBody
extends RefCounted
## Her skeleton and the geometry of moving it. Works in figure space: feet at the origin, y up,
## facing +z, her left at +x. Bones have no rest rotation, so a bone's rotation is how far it has turned.
##
## A frame goes: take a pose (compose), move the trunk (turn), then reach with hands and feet (reach),
## then write the lot to the skeleton (apply).

const SIDES: Array[StringName] = [&"l", &"r"]
const FINGERS: Array[StringName] = [&"index", &"middle", &"ring", &"little"]

var skeleton: Skeleton3D
var bank: MotionBank
var id: Dictionary[StringName, int] = {}
var parent: PackedInt32Array = PackedInt32Array()
## Joints on the resting figure.
var rest: PackedVector3Array = PackedVector3Array()
## This frame's pose, for each bone of the skeleton.
var rot: Array[Quaternion] = []
var pos: PackedVector3Array = PackedVector3Array()
var ankle_height: float = 0.0
var ball_height: float = 0.0
var leg_length: float = 0.0
var arm_length: float = 0.0
## How far each hand is closed: 0 flat, 1 a fist. And how far each thumb.
var curl: PackedFloat32Array = PackedFloat32Array([0.32, 0.32])
var thumb: PackedFloat32Array = PackedFloat32Array([0.25, 0.25])
var splay: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])

## How far each joint of each finger is folded, before it met anything: three for each of four fingers of each hand.
var folded: PackedFloat32Array = PackedFloat32Array()

## What each hand holds, and how far it has closed on it.
var grip: Array[PersonGrip.Hold] = [null, null]
var grip_in: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])

var _bank_id: PackedInt32Array = PackedInt32Array()
var _bank_up: PackedInt32Array = PackedInt32Array()
var _thigh: float = 0.0
var _calf: float = 0.0
var _upper: float = 0.0
var _fore: float = 0.0
var _curl_axis: Dictionary[int, Vector3] = {}
var _curl_side: Dictionary[int, Vector2] = {}
var _palm: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _reach_dir: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _digits: PackedInt32Array = PackedInt32Array()
var _from_bank: PackedInt32Array = PackedInt32Array()
## Every bone that hangs from each bone.
var _below: Array[PackedInt32Array] = []

func _init(s: Skeleton3D, motion: MotionBank) -> void:
	skeleton = s
	bank = motion
	for i: int in s.get_bone_count():
		id[StringName(s.get_bone_name(i))] = i
		parent.append(s.get_bone_parent(i))
		rest.append(s.get_bone_global_rest(i).origin)
		rot.append(Quaternion.IDENTITY)
		pos.append(rest[i])
	for b: String in bank.bones:
		_bank_id.append(id[StringName(b)])
	for i: int in bank.bones.size():
		var p: int = parent[_bank_id[i]]
		while p >= 0 and not _bank_id.has(p):
			p = parent[p]
		_bank_up.append(p)
	for i: int in rot.size():
		_from_bank.append(_bank_id.find(i))
		var list: PackedInt32Array = PackedInt32Array()
		for j: int in range(i + 1, rot.size()):
			if _hangs_from(j, i):
				list.append(j)
		_below.append(list)
	ankle_height = rest[id[&"foot_l"]].y
	ball_height = rest[id[&"ball_l"]].y
	_thigh = rest[id[&"thigh_l"]].distance_to(rest[id[&"calf_l"]])
	_calf = rest[id[&"calf_l"]].distance_to(rest[id[&"foot_l"]])
	_upper = rest[id[&"upperarm_l"]].distance_to(rest[id[&"forearm_l"]])
	_fore = rest[id[&"forearm_l"]].distance_to(rest[id[&"hand_l"]])
	leg_length = _thigh + _calf
	arm_length = _upper + _fore
	folded.resize(24)
	for side: StringName in SIDES:
		for finger: StringName in FINGERS + [&"thumb"]:
			for j: int in 3:
				_digits.append(id[StringName("%s%d_%s" % [finger, j + 1, side])])
	_find_fingers()

func _find_fingers() -> void:
	for k: int in 2:
		var s: String = "_" + String(SIDES[k])
		var hand: Vector3 = rest[id[StringName("hand" + s)]]
		var a: Vector3 = rest[id[StringName("index1" + s)]] - hand
		var b: Vector3 = rest[id[StringName("little1" + s)]] - hand
		# Out of the palm.
		var palm: Vector3 = a.cross(b).normalized() * (-1.0 if k == 0 else 1.0)
		_palm[k] = palm
		_reach_dir[k] = (rest[id[StringName("middle1" + s)]] - hand).normalized()
		for f: int in 4:
			for j: int in 3:
				var i: int = id[StringName("%s%d%s" % [FINGERS[f], j + 1, s])]
				var next: Vector3 = rest[id[StringName("%s%d%s" % [FINGERS[f], mini(j + 2, 3), s])]]
				var onward: Vector3 = (next - rest[i]).normalized() if j < 2 else (rest[i] - rest[parent[i]]).normalized()
				_curl_axis[i] = onward.cross(palm).normalized()
				_curl_side[i] = Vector2(j, f)

## Lays a pose of the bank over the skeleton. locals: one rotation for each bank bone, relative to the one above.
func compose(locals: Array[Quaternion], root: Vector3) -> void:
	for i: int in rot.size():
		var up: int = parent[i]
		rot[i] = Quaternion.IDENTITY if up < 0 else rot[up]
		var k: int = _from_bank[i]
		if k >= 0:
			rot[i] = locals[k] if _bank_up[k] < 0 else rot[_bank_up[k]] * locals[k]
	pos[0] = root
	place()

## The pose as it stands now, in the bank's terms.
func locals_of(out: Array[Quaternion]) -> void:
	for k: int in _bank_id.size():
		out[k] = rot[_bank_id[k]] if _bank_up[k] < 0 else rot[_bank_up[k]].inverse() * rot[_bank_id[k]]

## Works out where every joint is from the rotations.
func place(from: int = 0) -> void:
	for i: int in range(maxi(from, 1), pos.size()):
		var up: int = parent[i]
		if up >= 0:
			pos[i] = pos[up] + rot[up] * (rest[i] - rest[up])

func shift(by: Vector3) -> void:
	for i: int in pos.size():
		pos[i] += by

## Turns a bone, and everything that hangs from it, by a rotation in figure space.
func turn(bone: StringName, by: Quaternion) -> void:
	var b: int = id[bone]
	by = by.normalized()
	rot[b] = (by * rot[b]).normalized()
	for i: int in _below[b]:
		rot[i] = by * rot[i]
		pos[i] = pos[b] + by * (pos[i] - pos[b])

func _hangs_from(i: int, b: int) -> bool:
	while i > b:
		i = parent[i]
	return i == b

func at(bone: StringName) -> Vector3:
	return pos[id[bone]]

func way(bone: StringName) -> Quaternion:
	return rot[id[bone]]

## Bends a limb so that its end lands on target. hint: which way the knee or elbow points.
func _bend(upper: int, lower: int, end: int, a: float, b: float, target: Vector3, hint: Vector3, weight: float) -> void:
	var from: Vector3 = pos[upper]
	target = pos[end].lerp(target, weight)
	var to: Vector3 = target - from
	var d: float = clampf(to.length(), absf(a - b) + 0.02, (a + b) * 0.9985)
	var dir: Vector3 = to.normalized()
	var side: Vector3 = (hint - dir * hint.dot(dir)).normalized()
	var x: float = (a * a - b * b + d * d) / (2.0 * d)
	var joint: Vector3 = from + dir * x + side * sqrt(maxf(a * a - x * x, 0.0))
	var end_at: Vector3 = from + dir * d
	var was_upper: Vector3 = (pos[lower] - from).normalized()
	var turn_upper: Quaternion = Quaternion(was_upper, (joint - from).normalized())
	var was_lower: Vector3 = turn_upper * (pos[end] - pos[lower]).normalized()
	var turn_lower: Quaternion = Quaternion(was_lower, (end_at - joint).normalized()) * turn_upper
	rot[upper] = turn_upper * rot[upper]
	for i: int in _below[upper]:
		if i != end and not _below[end].has(i):
			rot[i] = (turn_lower if i == lower or _below[lower].has(i) else turn_upper) * rot[i]
	pos[lower] = joint
	pos[end] = end_at

## Puts a foot down: the ankle at a point, the foot turned as given.
func reach_foot(k: int, ankle: Vector3, turned: Quaternion, weight: float = 1.0, knee: Vector3 = Vector3.ZERO) -> void:
	var s: String = "_" + String(SIDES[k])
	var u: int = id[StringName("thigh" + s)]
	var l: int = id[StringName("calf" + s)]
	var e: int = id[StringName("foot" + s)]
	# The knee keeps pointing where the pose had it, unless told otherwise.
	var hint: Vector3 = knee
	if hint == Vector3.ZERO:
		var line: Vector3 = (pos[e] - pos[u]).normalized()
		var out: Vector3 = pos[l] - pos[u]
		out -= line * out.dot(line)
		var ahead: Vector3 = rot[u] * Vector3(0.10 if k == 0 else -0.10, 0.0, 1.0)
		hint = ahead.normalized() * 0.05 + out * smoothstep(0.0, 0.06, out.length())
	_bend(u, l, e, _thigh, _calf, ankle, hint, weight)
	var b: int = id[StringName("ball" + s)]
	var bend: Quaternion = rot[e].inverse() * rot[b]
	rot[e] = rot[e].slerp(turned, weight)
	rot[b] = rot[e] * bend
	pos[b] = pos[e] + rot[e] * (rest[b] - rest[e])

## Bends the toes back up, as when pushing off.
func toes(k: int, up: float) -> void:
	var b: int = id[&"ball_l" if k == 0 else &"ball_r"]
	var e: int = parent[b]
	rot[b] = rot[e] * Quaternion(Vector3.RIGHT, -up)

func knee_of(k: int) -> Vector3:
	return pos[id[&"calf_l" if k == 0 else &"calf_r"]]

func ankle_of(k: int) -> Vector3:
	return pos[id[&"foot_l" if k == 0 else &"foot_r"]]

func ball_of(k: int) -> Vector3:
	return pos[id[&"ball_l" if k == 0 else &"ball_r"]]

func hand_of(k: int) -> Vector3:
	return pos[id[&"hand_l" if k == 0 else &"hand_r"]]

## The middle of the palm.
func palm_of(k: int) -> Vector3:
	var h: int = id[&"hand_l" if k == 0 else &"hand_r"]
	return pos[h] + rot[h] * (_reach_dir[k] * 0.075 + _palm[k] * PersonGrip.PALM)

func palm_way(k: int) -> Vector3:
	return rot[id[&"hand_l" if k == 0 else &"hand_r"]] * _palm[k]

## Brings the wrist to a point. The shoulder gives a little for far reaches, but not for an arm that only hangs (slack 0).
## elbow: which way it points.
func reach_hand(k: int, wrist: Vector3, elbow: Vector3, weight: float, slack: float = 1.0) -> void:
	if weight < 0.002:
		return
	var s: String = "_" + String(SIDES[k])
	var u: int = id[StringName("upperarm" + s)]
	var c: StringName = StringName("clavicle" + s)
	var far: float = (wrist - pos[u]).length() / arm_length
	var give: float = smoothstep(0.65, 1.15, far) * 0.32 * weight * slack
	if give > 0.001:
		var a: Vector3 = (pos[u] - at(c)).normalized()
		var b: Vector3 = (wrist - at(c)).normalized()
		turn(c, Quaternion.IDENTITY.slerp(Quaternion(a, b), give))
	_bend(u, id[StringName("forearm" + s)], id[StringName("hand" + s)], _upper, _fore, wrist, elbow, weight)
	_carry_hand(k)

func _carry_hand(k: int) -> void:
	var h: int = id[&"hand_l" if k == 0 else &"hand_r"]
	for i: int in _below[h]:
		rot[i] = rot[h]

## A hand hangs in line with its forearm, more or less. amount: how far to straighten the wrist.
func ease_wrists(amount: float) -> void:
	for k: int in 2:
		var h: int = id[&"hand_l" if k == 0 else &"hand_r"]
		var f: Quaternion = rot[id[&"forearm_l" if k == 0 else &"forearm_r"]]
		var bent: Quaternion = f.inverse() * rot[h]
		rot[h] = (f * bent.slerp(Quaternion.IDENTITY, amount)).normalized()
		_carry_hand(k)

## How far a wrist is bent out of line with its forearm, in radians. Past about 1.1 it hurts.
func wrist_bend(k: int) -> float:
	var h: int = id[&"hand_l" if k == 0 else &"hand_r"]
	var l: int = id[&"forearm_l" if k == 0 else &"forearm_r"]
	return (pos[h] - pos[l]).angle_to(rot[h] * (rest[h] - rest[l]))

## Which way to put the elbow so that the wrist is easy, for a hand that must be here and turned like this.
## Down by her side if that will do, and only as far out as it helps.
func easy_elbow(k: int, wrist: Vector3, turned: Quaternion) -> Vector3:
	var s: String = "_" + String(SIDES[k])
	var h: int = id[StringName("hand" + s)]
	var from: Vector3 = pos[id[StringName("upperarm" + s)]]
	var side: float = 1.0 if k == 0 else -1.0
	var along: Vector3 = turned * (rest[h] - rest[id[StringName("forearm" + s)]]).normalized()
	var to: Vector3 = wrist - from
	var d: float = clampf(to.length(), absf(_upper - _fore) + 0.02, (_upper + _fore) * 0.9985)
	var dir: Vector3 = to.normalized()
	var x: float = (_upper * _upper - _fore * _fore + d * d) / (2.0 * d)
	var out: float = sqrt(maxf(_upper * _upper - x * x, 0.0))
	# Once her wrist is over her shoulder, down is hardly a direction: there it goes out and in front.
	var down: Vector3 = Vector3(side * 0.12, -1.0, -0.22).lerp(Vector3(side * 0.50, -0.95, 0.42), smoothstep(-0.35, 0.60, dir.y))
	down = (down - dir * down.dot(dir)).normalized()
	# Square to that, on the side away from her.
	var aside: Vector3 = dir.cross(down)
	if aside.x * side < 0.0:
		aside = -aside
	var ways: PackedVector3Array = PackedVector3Array()
	var costs: PackedFloat32Array = PackedFloat32Array()
	var least: float = INF
	for i: int in 24:
		var a: float = -0.25 + 0.075 * i
		ways.append(down * cos(a) + aside * sin(a))
		var bent: float = (dir * (d - x) - ways[i] * out).angle_to(along)
		costs.append(pow(maxf(bent - 0.80, 0.0), 2.0) * 3.0 + pow(maxf(bent - 1.10, 0.0), 2.0) * 14.0 + a * a * 0.75)
		least = minf(least, costs[i])
	# Every place it could be has a say, the easier the louder, so it never flips from one to another.
	var sum: Vector3 = Vector3.ZERO
	for i: int in ways.size():
		sum += ways[i] * exp((least - costs[i]) * 20.0)
	return sum.normalized()

## Turns the head to face a way, sharing the movement along the neck.
func aim_head(want: Quaternion) -> void:
	var by: Quaternion = (want * rot[id[&"head"]].inverse()).normalized()
	if by.w < 0.0:
		by = -by
	turn(&"neck", Quaternion.IDENTITY.slerp(by, 0.28))
	turn(&"neck2", Quaternion.IDENTITY.slerp(by, 0.32))
	turn(&"head", (want * rot[id[&"head"]].inverse()).normalized())

## Turns a hand so its fingers point one way and its palm faces another.
func aim_hand(k: int, fingers: Vector3, palm: Vector3, weight: float) -> void:
	if weight < 0.002:
		return
	var h: int = id[&"hand_l" if k == 0 else &"hand_r"]
	rot[h] = rot[h].slerp(hand_turn(k, fingers, palm), weight)
	_carry_hand(k)

## The turn that points a hand's fingers one way and its palm another.
func hand_turn(k: int, fingers: Vector3, palm: Vector3) -> Quaternion:
	var x: Vector3 = fingers.normalized()
	var y: Vector3 = (palm - x * palm.dot(x)).normalized()
	var x0: Vector3 = _reach_dir[k]
	var y0: Vector3 = (_palm[k] - x0 * _palm[k].dot(x0)).normalized()
	var want: Basis = Basis(x, y, x.cross(y)) * Basis(x0, y0, x0.cross(y0)).transposed()
	return want.get_rotation_quaternion()

## Brings a hand to a thing and closes it. middle: of the thing; out and along: how it lies; closed: 0 open to 1 held.
func take(k: int, hold: PersonGrip.Hold, middle: Vector3, turned: Quaternion, elbow: Vector3, weight: float, closed: float) -> void:
	if weight < 0.002:
		return
	reach_hand(k, middle - turned * hold.middle, elbow, weight)
	var h: int = id[&"hand_l" if k == 0 else &"hand_r"]
	rot[h] = rot[h].slerp(turned, weight)
	_carry_hand(k)
	grip[k] = hold
	grip_in[k] = maxf(grip_in[k], closed)

func upper_arm() -> float:
	return _upper

func thigh() -> float:
	return _thigh

## Turns a hand, with its fingers.
func hold_way(k: int, turned: Quaternion) -> void:
	rot[id[&"hand_l" if k == 0 else &"hand_r"]] = turned
	_carry_hand(k)

func reach_way(k: int) -> Vector3:
	return _reach_dir[k]

func palm_rest(k: int) -> Vector3:
	return _palm[k]

## The bone of a finger's joint, or a thumb's (f 4).
func finger_bone(k: int, f: int, j: int) -> int:
	return _digits[k * 15 + f * 3 + j]

## Which way that part of it points, in the space of that bone.
func onward(k: int, f: int, j: int) -> Vector3:
	var i: int = finger_bone(k, f, j)
	return (rest[finger_bone(k, f, j + 1)] - rest[i]).normalized() if j < 2 else (rest[i] - rest[parent[i]]).normalized()

## The axis a finger's joint folds about, or a thumb's (f 4), in the space of that bone.
func fold_axis(k: int, f: int, j: int) -> Vector3:
	return _thumb_axis(k) if f == 4 else _curl_axis[finger_bone(k, f, j)]

func finger_axis(k: int, f: int) -> Vector3:
	return _curl_axis[id[StringName("%s1_%s" % [FINGERS[f], SIDES[k]])]]

func _fan(k: int, f: int, wide: float) -> Quaternion:
	return Quaternion(_palm[k], (f - 1.5) * (0.035 + 0.10 * wide) * (-1.0 if k == 0 else 1.0))

## Where a finger's joints and its tip are when it folds this far, in hand space.
func finger_joints(k: int, f: int, fold: PackedFloat32Array, tip: float) -> PackedVector3Array:
	var q: Quaternion = _fan(k, f, 0.0)
	var out: PackedVector3Array = PackedVector3Array()
	var hand: Vector3 = rest[id[StringName("hand_" + SIDES[k])]]
	var p: Vector3 = Vector3.ZERO
	var was: Vector3 = Vector3.ZERO
	for j: int in 3:
		var i: int = id[StringName("%s%d_%s" % [FINGERS[f], j + 1, SIDES[k]])]
		p = rest[i] - hand if j == 0 else p + q * (rest[i] - was)
		was = rest[i]
		q = q * Quaternion(_curl_axis[i], fold[j])
		out.append(p)
		if j == 2:
			out.append(p + q * (rest[i] - rest[parent[i]]).normalized() * tip)
	return out

## Each thumb joint's turn. p: swung out from the hand, round to face the fingers, and folded twice.
func thumb_turns(k: int, p: PackedFloat32Array) -> Array[Quaternion]:
	var s: float = -1.0 if k == 0 else 1.0
	var fold: Vector3 = _thumb_axis(k)
	return [Quaternion(_reach_dir[k], p[1] * -s) * Quaternion(_palm[k], p[0] * s), Quaternion(fold, p[2]), Quaternion(fold, p[3])]

func _thumb_axis(k: int) -> Vector3:
	return (finger_axis(k, 0) * 0.6 + _reach_dir[k] * (0.8 if k == 0 else -0.8)).normalized()

func thumb_joints(k: int, turns: Array[Quaternion], tip: float) -> PackedVector3Array:
	var q: Quaternion = Quaternion.IDENTITY
	var out: PackedVector3Array = PackedVector3Array()
	var hand: Vector3 = rest[id[StringName("hand_" + SIDES[k])]]
	var p: Vector3 = Vector3.ZERO
	var was: Vector3 = Vector3.ZERO
	for j: int in 3:
		var i: int = id[StringName("thumb%d_%s" % [j + 1, SIDES[k]])]
		p = rest[i] - hand if j == 0 else p + q * (rest[i] - was)
		was = rest[i]
		q = q * turns[j]
		out.append(p)
		if j == 2:
			out.append(p + q * (rest[i] - rest[parent[i]]).normalized() * tip)
	return out

## Closes the fingers, each as far as it is meant to be.
func close_fingers() -> void:
	for k: int in 2:
		var s: String = "_" + String(SIDES[k])
		var h: int = id[StringName("hand" + s)]
		var held: float = grip_in[k] if grip[k] != null else 0.0
		for f: int in 4:
			for j: int in 3:
				var i: int = id[StringName("%s%d%s" % [FINGERS[f], j + 1, s])]
				# Little fingers close further than index fingers, and a relaxed hand never lies flat.
				var amount: float = curl[k] * [1.15, 1.55, 0.95][j] * (0.86 + 0.09 * f)
				if held > 0.0:
					amount = lerpf(amount, grip[k].fingers[f * 3 + j], held)
				folded[k * 12 + f * 3 + j] = amount
				var q: Quaternion = Quaternion(_curl_axis[i], amount)
				if j == 0:
					q = _fan(k, f, splay[k] * (1.0 - held)) * q
				rot[i] = (rot[h] if j == 0 else rot[parent[i]]) * q
				pos[i] = pos[parent[i]] + rot[parent[i]] * (rest[i] - rest[parent[i]])
		var across: Vector3 = _thumb_axis(k)
		for j: int in 3:
			var i: int = id[StringName("thumb%d%s" % [j + 1, s])]
			var base: Quaternion = rot[h] if j == 0 else rot[parent[i]]
			if j == 0:
				# Modelled stretched out; at rest it lies along the hand.
				base *= Quaternion(_palm[k], (0.50 - 0.45 * splay[k]) * (-1.0 if k == 0 else 1.0))
			rot[i] = base * Quaternion(across, thumb[k] * [0.5, 0.55, 0.7][j])
			if held > 0.0:
				var above: Quaternion = rot[h] if j == 0 else rot[parent[i]]
				rot[i] = rot[i].slerp(above * grip[k].thumb[j], held)
			pos[i] = pos[parent[i]] + rot[parent[i]] * (rest[i] - rest[parent[i]])

## Shares each limb's twist along it.
func twist() -> void:
	for k: int in 2:
		var s: String = "_" + String(SIDES[k])
		var h: int = id[StringName("hand" + s)]
		# Forearm: the skin follows the hand's roll more and more toward the wrist.
		_share(StringName("forearm_twist" + s), StringName("forearm" + s), h, 0.6)
		_share(StringName("upperarm_twist" + s), StringName("upperarm" + s), id[StringName("forearm" + s)], 0.45)
		_share(StringName("thigh_twist" + s), StringName("thigh" + s), id[StringName("calf" + s)], 0.45)

## Shares each limb's twist along it, and hands the pose to the skeleton.
func apply() -> void:
	twist()
	skeleton.set_bone_pose_position(0, pos[0])
	for i: int in rot.size():
		var up: int = parent[i]
		skeleton.set_bone_pose_rotation(i, (rot[i] if up < 0 else rot[up].inverse() * rot[i]).normalized())

## A twist bone turns about its limb by part of what the bone beyond it has rolled.
func _share(twist: StringName, limb: StringName, beyond: int, part: float) -> void:
	var l: int = id[limb]
	var t: int = id[twist]
	var axis: Vector3 = (rest[beyond] - rest[l]).normalized()
	var rel: Quaternion = rot[l].inverse() * rot[beyond]
	if rel.w < 0.0:
		rel = -rel
	var along: float = Vector3(rel.x, rel.y, rel.z).dot(axis)
	var roll: float = 2.0 * atan2(along, rel.w)
	rot[t] = rot[l] * Quaternion(axis, clampf(roll, -1.9, 1.9) * part)
	pos[t] = pos[l] + rot[l] * (rest[t] - rest[l])
