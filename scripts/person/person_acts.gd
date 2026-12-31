class_name PersonActs
extends RefCounted
## The longer things she does by herself once you have asked for them: getting onto the slide, pulling herself out of
## the pool, over the rim of the hot tub, gathering herself to jump.
##
## Each is a set of tracks, one for every part of her that matters, in a space that stands still in the world: y is up,
## z the way she is going, x to her left. A hand or a foot that stays put on its track stays put on the thing it is on.
## Between keys everything runs on without a stop, and what is the same at two keys is held between them.

## One act, ready to be played: where it happens and what each part of her does.
class Act:
	var name: StringName
	var frame: Transform3D = Transform3D.IDENTITY
	## Which way she faces when her own turn is 0, as a Godot yaw.
	var yaw: float = 0.0
	var length: float = 1.0
	## Where she stands before it begins, in the act's own space.
	var stands: Vector3 = Vector3.ZERO
	## Part -> keys, each a time and three numbers.
	var tracks: Dictionary[StringName, Array] = {}
	## Played from the end to the beginning.
	var backwards: bool = false
	var time: float = 0.0
	## Feet that are on the ground, or as good as: she makes a print or a splash there. Time and foot.
	var steps: Array[Vector2] = []
	## They are heard when it is played backwards as well.
	var sounds_both_ways: bool = false
	## How fast it goes, where 1 is as it was meant.
	var rate: float = 1.0
	## Where she looks besides, added to her head's own track.
	var glance: Vector3 = Vector3.ZERO

	## Where she is, as the place under her hips, and which way she faces.
	func place() -> Vector3:
		var hips: Vector3 = at(&"hips", now())
		return frame * Vector3(hips.x, at(&"ground", now()).y if tracks.has(&"ground") else hips.y - 0.885, hips.z)

	func faces() -> float:
		return yaw + at(&"lean", now()).z

	## Where a part is at a time.
	func at(part: StringName, t: float) -> Vector3:
		return PersonActs.along(tracks[part], t) if tracks.has(part) else Vector3.ZERO

	func now() -> float:
		return clampf(length - time if backwards else time, 0.0, length)

	func is_over() -> bool:
		return time >= length

	## Goes back the way she came, from wherever she has got to.
	func turn_back() -> void:
		time = length - clampf(time, 0.0, length)
		backwards = not backwards

	## The same act with left and right changed over.
	func mirrored() -> Act:
		var other: Dictionary[StringName, Array] = {}
		for part: StringName in tracks:
			var keys: Array = []
			for k: Vector4 in tracks[part]:
				match part:
					&"lean":
						keys.append(Vector4(k.x, k.y, -k.z, -k.w))
					&"back", &"head":
						keys.append(Vector4(k.x, k.y, -k.z, -k.w))
					&"hold_l", &"hold_r":
						keys.append(k)
					&"turn_l", &"turn_r":
						keys.append(Vector4(k.x, -k.y, k.z, k.w))
					_:
						keys.append(Vector4(k.x, -k.y, k.z, k.w))
			var there: String = String(part)
			if there.ends_with("_l"):
				there = there.trim_suffix("_l") + "_r"
			elif there.ends_with("_r"):
				there = there.trim_suffix("_r") + "_l"
			other[StringName(there)] = keys
		tracks = other
		stands.x = -stands.x
		for i: int in steps.size():
			steps[i].y = 1.0 - steps[i].y
		return self

	## Begins from where she really is instead of where the act would have her.
	func start_from(hips: Vector3, ankles: Array[Vector3], turn: float) -> void:
		_begin_at(&"hips", hips)
		for k: int in 2:
			_begin_at(&"foot_l" if k == 0 else &"foot_r", ankles[k])
		var first: int = tracks[&"lean"].size() - 1 if backwards else 0
		var lean: Vector4 = tracks[&"lean"][first]
		tracks[&"lean"][first] = Vector4(lean.x, lean.y, lean.z, turn)

	func _begin_at(part: StringName, really: Vector3) -> void:
		var keys: Array = tracks[part]
		var was: Vector4 = keys[keys.size() - 1 if backwards else 0]
		for n: int in keys.size():
			var i: int = keys.size() - 1 - n if backwards else n
			# Everything that was still where it began.
			if (keys[i] as Vector4).y == was.y and (keys[i] as Vector4).z == was.z and (keys[i] as Vector4).w == was.w:
				keys[i] = Vector4((keys[i] as Vector4).x, really.x, really.y, really.z)
			else:
				break

## Beside the hot tub she stands this far along the rim from where she will sit on it, turned this far to her left from
## the way she will face in the water.
const BESIDE: float = 0.34
const SIDEWAYS: float = 1.72
const HAND: Array[StringName] = [&"hand_l", &"hand_r"]
const FOOT: Array[StringName] = [&"foot_l", &"foot_r"]

var body: PersonBody
var poses: PersonPoses
## How far short of its place the worst hand and foot fell in the last pose, in metres. For tests and tuning.
var short: Vector2 = Vector2.ZERO

func _init(b: PersonBody, p: PersonPoses) -> void:
	body = b
	poses = p

## A smooth run through keys that never swings past any of them.
static func along(keys: Array, t: float) -> Vector3:
	var n: int = keys.size()
	if n == 1 or t <= (keys[0] as Vector4).x:
		return _value(keys[0])
	if t >= (keys[n - 1] as Vector4).x:
		return _value(keys[n - 1])
	var i: int = 0
	while t > (keys[i + 1] as Vector4).x:
		i += 1
	var a: Vector4 = keys[i]
	var b: Vector4 = keys[i + 1]
	var h: float = b.x - a.x
	var s: float = (t - a.x) / h
	var before: Vector3 = _slope(keys, i)
	var after: Vector3 = _slope(keys, i + 1)
	var s2: float = s * s
	var s3: float = s2 * s
	return _value(a) * (2.0 * s3 - 3.0 * s2 + 1.0) + before * h * (s3 - 2.0 * s2 + s) + _value(b) * (3.0 * s2 - 2.0 * s3) + after * h * (s3 - s2)

static func _value(k: Vector4) -> Vector3:
	return Vector3(k.y, k.z, k.w)

## How fast it goes through a key: not at all at a turning point or beside a stretch where it is held.
static func _slope(keys: Array, i: int) -> Vector3:
	if i == 0 or i == keys.size() - 1:
		return Vector3.ZERO
	var a: Vector4 = keys[i - 1]
	var b: Vector4 = keys[i]
	var c: Vector4 = keys[i + 1]
	var h0: float = b.x - a.x
	var h1: float = c.x - b.x
	var d0: Vector3 = (_value(b) - _value(a)) / h0
	var d1: Vector3 = (_value(c) - _value(b)) / h1
	var out: Vector3 = Vector3.ZERO
	for q: int in 3:
		if d0[q] * d1[q] > 0.0:
			var w0: float = 2.0 * h1 + h0
			var w1: float = h1 + 2.0 * h0
			out[q] = (w0 + w1) / (w0 / d0[q] + w1 / d1[q])
	return out

## Puts her in the act. figure: figure space to world, already standing under her hips and facing her way.
##   hips         where the middle of her pelvis is
##   lean         forward, to her right side, and how far she has turned to her left from the way the act goes
##   back         how far her back is curled, bent sideways and twisted
##   head         down, to her left, tipped
##   hand_l/_r    where a wrist is, when it holds something
##   hold_l/_r    how firmly (0 hangs loose), how closed the hand, how high the free arm is lifted out
##   point_l/_r   which way the fingers point; palm_l/_r which way the palm faces; elbow_l/_r where the elbow goes
##   foot_l/_r    where an ankle is; turn_l/_r how far the foot turns out to her left, tips its toes down, and bends them
##   knee_l/_r    which way the knee goes
##   ground       how high whatever carries her is, where that isn't simply a leg's length under her hips
func pose(act: Act, figure: Transform3D) -> void:
	var t: float = act.now()
	var to: Transform3D = figure.affine_inverse() * act.frame
	var lean: Vector3 = act.at(&"lean", t)
	poses.fresh(to * act.at(&"hips", t), lean.x, lean.y)
	var back: Vector3 = act.at(&"back", t)
	poses.spine(back.x, back.y, back.z)
	var head: Vector3 = act.at(&"head", t) + act.glance
	poses.nod(head.x, head.y, head.z)
	short = Vector2.ZERO
	for k: int in 2:
		var s: String = "_l" if k == 0 else "_r"
		var side: float = 1.0 if k == 0 else -1.0
		var ankle: Vector3 = to * act.at(FOOT[k], t)
		var turn: Vector3 = act.at(StringName("turn" + s), t)
		var knee: Vector3 = to.basis * act.at(StringName("knee" + s), t) if act.tracks.has(StringName("knee" + s)) else Vector3(side * 0.10, 0.1, 1.0)
		body.reach_foot(k, ankle, Quaternion(Vector3.UP, turn.x - lean.z) * Quaternion(Vector3.RIGHT, turn.y), 1.0, knee)
		if absf(turn.z) > 0.01:
			body.toes(k, turn.z)
		short.y = maxf(short.y, body.ankle_of(k).distance_to(ankle))
		var hold: Vector3 = act.at(StringName("hold" + s), t)
		var shoulder: Vector3 = body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
		# An arm with nothing to hold hangs, or is held out a little for balance.
		var chest: Quaternion = body.way(&"spine4")
		var loose: Vector3 = shoulder + Vector3(side * 0.05, -body.arm_length * 0.97, 0.06).lerp(chest * Vector3(side * 0.34, -0.20, 0.16), hold.z)
		var wrist: Vector3 = loose
		var fingers: Vector3 = Vector3(side * 0.25 * hold.z, -1.0 + 0.7 * hold.z, 0.15 + 0.5 * hold.z)
		var palm: Vector3 = Vector3(-side, -0.6 * hold.z, -0.1)
		var elbow: Vector3 = Vector3(side * 0.5, -0.4, -0.8)
		if hold.x > 0.001 and act.tracks.has(HAND[k]):
			var place: Vector3 = to * act.at(HAND[k], t)
			var w: float = smoothstep(0.0, 1.0, hold.x)
			wrist = loose.lerp(place, w)
			fingers = fingers.normalized().lerp((to.basis * act.at(StringName("point" + s), t)).normalized(), w)
			palm = palm.normalized().lerp((to.basis * act.at(StringName("palm" + s), t)).normalized(), w)
			if act.tracks.has(StringName("elbow" + s)):
				elbow = elbow.lerp(to.basis * act.at(StringName("elbow" + s), t), w)
		body.reach_hand(k, wrist, elbow, 1.0)
		if hold.x > 0.99:
			short.x = maxf(short.x, body.hand_of(k).distance_to(wrist))
		body.aim_hand(k, fingers, palm, 1.0)
		body.curl[k] = lerpf(0.35, hold.y, hold.x)
		body.splay[k] = 0.25 * hold.z

# --- The acts ------------------------------------------------------------------------

## Onto the slide. She takes the rail, steps up and over into the tub one foot after the other, lowers herself on her
## hands between its rims, stretches her legs out into the flume and settles back.
## frame: on the deck under where she will sit, facing down the slide. drop: how far under the deck the tub's floor is.
static func mount(frame: Transform3D, yaw: float, drop: float, rise: float, seat: float) -> Act:
	var a: Act = Act.new()
	a.name = &"mount"
	a.frame = frame
	a.yaw = yaw
	a.length = 3.05
	a.stands = Vector3(0.14, 0.0, -1.10)
	var f: float = 0.094 - drop
	var s: float = 0.094 + rise
	a.tracks = {
		&"hips": [Vector4(0.0, 0.14, 0.885, -1.10), Vector4(0.30, 0.17, 0.865, -1.03), Vector4(0.62, 0.20, 0.930, -0.80), Vector4(1.05, 0.20, 0.800, -0.44),
			Vector4(1.52, 0.13, 0.770, -0.21), Vector4(1.90, 0.06, 0.520, -0.15), Vector4(2.28, 0.01, seat + 0.090, -0.03), Vector4(2.45, 0.0, seat + 0.078, 0.0), Vector4(3.05, 0.0, seat + 0.095, 0.0)],
		&"ground": [Vector4(0.0, 0.0, 0.0, 0.0), Vector4(0.9, 0.0, 0.0, 0.0), Vector4(2.40, 0.0, seat + 0.12, 0.0), Vector4(3.05, 0.0, seat + 0.12, 0.0)],
		&"lean": [Vector4(0.0, 0.0, 0.0, 0.0), Vector4(0.45, 0.24, -0.03, 0.0), Vector4(1.05, 0.26, -0.05, 0.05), Vector4(1.52, 0.24, 0.0, 0.0), Vector4(1.90, 0.48, 0.0, 0.0), Vector4(2.40, -0.06, 0.0, 0.0), Vector4(3.05, -0.46, 0.0, 0.0)],
		&"back": [Vector4(0.0, 0.0, 0.0, 0.0), Vector4(0.45, 0.12, 0.0, 0.10), Vector4(1.05, 0.16, 0.0, 0.06), Vector4(1.90, 0.40, 0.0, 0.0), Vector4(2.40, 0.36, 0.0, 0.0), Vector4(3.05, 0.44, 0.0, 0.0)],
		# Down at her feet while they find their places, then up and out along the way she is going.
		&"head": [Vector4(0.0, 0.0, 0.0, 0.0), Vector4(0.35, 0.34, 0.0, 0.0), Vector4(1.35, 0.36, 0.0, 0.0), Vector4(1.90, -0.10, 0.0, 0.0), Vector4(2.40, 0.10, 0.0, 0.0), Vector4(3.05, 0.10, 0.0, 0.0)],
		&"foot_r": [Vector4(0.0, 0.05, 0.094, -1.08), Vector4(0.12, 0.05, 0.094, -1.08), Vector4(0.36, 0.06, s + 0.13, -0.92), Vector4(0.58, 0.08, s, -0.70), Vector4(1.10, 0.08, s, -0.70),
			Vector4(1.32, 0.03, s + 0.17, -0.46), Vector4(1.56, -0.04, f, -0.18), Vector4(2.12, -0.05, f, -0.12), Vector4(2.32, -0.09, f + 0.14, 0.32), Vector4(2.58, -0.10, seat + 0.085, 0.76), Vector4(3.05, -0.10, seat + 0.085, 0.80)],
		&"foot_l": [Vector4(0.0, 0.26, 0.094, -1.04), Vector4(0.46, 0.26, 0.094, -1.04), Vector4(0.62, 0.26, 0.20, -0.98), Vector4(0.84, 0.25, s + 0.20, -0.62), Vector4(1.08, 0.24, f, -0.26), Vector4(1.72, 0.24, f, -0.26),
			Vector4(1.98, 0.18, f + 0.12, 0.16), Vector4(2.30, 0.10, seat + 0.11, 0.72), Vector4(3.05, 0.10, seat + 0.085, 0.80)],
		&"turn_l": [Vector4(0.0, 0.12, 0.0, 0.0), Vector4(0.44, 0.12, 0.0, 0.0), Vector4(0.62, 0.12, 0.75, 0.5), Vector4(0.86, 0.10, 0.25, 0.0), Vector4(1.08, 0.10, 0.0, 0.0), Vector4(1.72, 0.10, 0.0, 0.0), Vector4(2.30, 0.12, -0.75, 0.0), Vector4(3.05, 0.12, -0.80, 0.0)],
		&"turn_r": [Vector4(0.0, -0.10, 0.0, 0.0), Vector4(0.36, -0.10, 0.15, 0.0), Vector4(0.58, -0.10, 0.0, 0.0), Vector4(1.00, -0.10, 0.0, 0.0), Vector4(1.16, -0.10, 0.6, 0.4), Vector4(1.56, -0.08, 0.0, 0.0), Vector4(2.12, -0.08, 0.0, 0.0), Vector4(2.58, -0.12, -0.75, 0.0), Vector4(3.05, -0.12, -0.80, 0.0)],
		&"knee_l": [Vector4(0.0, 0.05, 0.1, 1.0), Vector4(1.5, 0.15, 0.2, 1.0), Vector4(2.2, 0.15, 1.0, 0.6), Vector4(3.05, 0.12, 1.0, 0.1)],
		&"knee_r": [Vector4(0.0, -0.05, 0.1, 1.0), Vector4(1.5, -0.15, 0.2, 1.0), Vector4(2.2, -0.15, 1.0, 0.6), Vector4(3.05, -0.12, 1.0, 0.1)],
		# One hand on the rail until both feet are in, then both on the rims.
		&"hand_l": [Vector4(0.0, 0.615, 1.030, -0.660), Vector4(1.12, 0.615, 1.030, -0.620), Vector4(1.42, 0.620, 0.975, -0.430), Vector4(1.60, 0.600, 0.840, -0.260), Vector4(1.86, 0.560, 0.565, 0.000), Vector4(2.62, 0.560, 0.565, 0.040), Vector4(3.05, 0.50, 0.545, 0.10)],
		&"hand_r": [Vector4(0.0, -0.560, 0.620, -0.080), Vector4(1.70, -0.560, 0.565, 0.000), Vector4(2.62, -0.560, 0.565, 0.040), Vector4(3.05, -0.50, 0.545, 0.10)],
		&"hold_l": [Vector4(0.0, 0.0, 0.35, 0.2), Vector4(0.42, 1.0, 0.75, 0.2), Vector4(1.60, 1.0, 0.55, 0.2), Vector4(1.86, 1.0, 0.45, 0.2), Vector4(2.80, 1.0, 0.45, 0.2), Vector4(3.05, 0.6, 0.45, 0.2)],
		&"hold_r": [Vector4(0.0, 0.0, 0.35, 0.0), Vector4(0.50, 0.0, 0.30, 0.65), Vector4(1.40, 0.0, 0.30, 0.65), Vector4(1.86, 1.0, 0.45, 0.4), Vector4(2.80, 1.0, 0.45, 0.2), Vector4(3.05, 0.6, 0.45, 0.2)],
		&"point_l": [Vector4(0.0, 0.25, -0.15, 1.0), Vector4(1.42, 0.2, -0.45, 1.0), Vector4(1.86, 0.55, -0.25, 1.0), Vector4(3.05, 0.45, -0.25, 1.0)],
		&"point_r": [Vector4(0.0, -0.55, -0.25, 1.0), Vector4(3.05, -0.45, -0.25, 1.0)],
		&"palm_l": [Vector4(0.0, 0.1, -1.0, -0.1), Vector4(3.05, 0.15, -1.0, -0.2)],
		&"palm_r": [Vector4(0.0, -0.15, -1.0, -0.2)],
		&"elbow_l": [Vector4(0.0, 0.6, -0.5, -0.7), Vector4(1.86, 0.7, 0.2, -1.0), Vector4(3.05, 0.8, 0.0, -0.8)],
		&"elbow_r": [Vector4(0.0, -0.7, 0.2, -1.0), Vector4(3.05, -0.8, 0.0, -0.8)]}
	a.steps = [Vector2(0.58, 1.0), Vector2(1.08, 0.0), Vector2(1.56, 1.0)]
	return a

## Out of the pool. She comes up to the edge and lays one hand on it and then the other, sinks to gather herself, and
## presses up until her arms are straight and her hips are at the edge; a knee goes up, the other foot goes past it, and she
## stands, with the water running off her.
## frame: at the edge, level with its top, facing the deck. low: how far down the water is. ends: how far in she comes to stand,
## and lip: how far below the edge that is.
static func climb(frame: Transform3D, yaw: float, low: float, ends: float, lip: float) -> Act:
	var a: Act = Act.new()
	a.name = &"climb"
	a.frame = frame
	a.yaw = yaw
	a.length = 3.35
	var h: float = 0.094 - lip
	var w: float = -low
	a.tracks = {
		&"hips": [Vector4(0.0, 0.0, w - 0.56, -0.50), Vector4(0.46, 0.0, w - 0.54, -0.31), Vector4(0.80, 0.0, w - 0.68, -0.29), Vector4(1.16, 0.0, w - 0.18, -0.26), Vector4(1.50, 0.0, 0.085, -0.17), Vector4(1.72, 0.01, 0.125, -0.15),
			Vector4(2.12, 0.03, 0.435, -0.02), Vector4(2.34, 0.04, 0.475, 0.05), Vector4(2.62, 0.04, 0.650, lerpf(0.15, ends - 0.10, 0.6)), Vector4(3.02, 0.01, 0.862 - lip, ends - 0.01), Vector4(3.35, 0.0, 0.885 - lip, ends)],
		&"lean": [Vector4(0.0, 0.14, 0.0, 0.0), Vector4(0.80, 0.04, 0.0, 0.0), Vector4(1.16, 0.26, 0.0, 0.0), Vector4(1.50, 0.42, 0.03, 0.0), Vector4(1.72, 0.50, 0.05, 0.0), Vector4(2.12, 0.86, 0.02, 0.0), Vector4(2.36, 0.72, 0.0, 0.0), Vector4(2.70, 0.55, 0.0, 0.0), Vector4(3.05, 0.14, 0.0, 0.0), Vector4(3.35, 0.0, 0.0, 0.0)],
		&"back": [Vector4(0.0, 0.10, 0.0, 0.0), Vector4(0.80, -0.06, 0.0, 0.0), Vector4(1.50, 0.12, 0.0, 0.0), Vector4(2.12, 0.42, 0.0, 0.0), Vector4(2.70, 0.40, 0.0, -0.05), Vector4(3.05, 0.14, 0.0, 0.0), Vector4(3.35, 0.02, 0.0, 0.0)],
		&"head": [Vector4(0.0, -0.10, 0.0, 0.0), Vector4(0.40, 0.06, 0.0, 0.0), Vector4(0.80, -0.36, 0.0, 0.0), Vector4(1.16, -0.18, 0.0, 0.0), Vector4(1.50, -0.24, 0.0, 0.0), Vector4(2.12, -0.42, 0.0, 0.0), Vector4(2.70, -0.30, 0.0, 0.0), Vector4(3.35, 0.0, 0.0, 0.0)],
		&"foot_r": [Vector4(0.0, -0.13, w - 1.22, -0.50), Vector4(0.42, -0.13, w - 1.24, -0.30), Vector4(0.80, -0.12, w - 1.36, -0.46), Vector4(1.02, -0.11, w - 1.02, -0.30), Vector4(1.22, -0.11, w - 0.86, -0.52), Vector4(1.50, -0.10, -0.64, -0.34),
			Vector4(1.72, -0.11, -0.46, -0.50), Vector4(1.94, -0.14, -0.10, -0.52), Vector4(2.12, -0.13, 0.075, -0.33), Vector4(2.46, -0.13, 0.075, -0.31), Vector4(2.70, -0.12, 0.24, 0.0), Vector4(2.98, -0.10, h, ends - 0.085), Vector4(3.35, -0.10, h, ends - 0.085)],
		&"foot_l": [Vector4(0.0, 0.13, w - 1.30, -0.30), Vector4(0.42, 0.13, w - 1.20, -0.52), Vector4(0.80, 0.12, w - 1.38, -0.32), Vector4(1.02, 0.11, w - 1.00, -0.54), Vector4(1.22, 0.11, w - 0.86, -0.32), Vector4(1.50, 0.10, -0.62, -0.42),
			Vector4(1.80, 0.10, -0.56, -0.32), Vector4(2.08, 0.12, -0.16, -0.36), Vector4(2.28, 0.17, 0.27, -0.08), Vector4(2.50, 0.125, h, ends - 0.05), Vector4(3.35, 0.125, h, ends - 0.05)],
		&"turn_r": [Vector4(0.0, -0.1, 0.9, 0.0), Vector4(1.50, -0.1, 0.95, 0.0), Vector4(1.94, -0.1, 1.45, 0.0), Vector4(2.12, -0.05, 1.45, 0.0), Vector4(2.44, -0.05, 1.35, 0.4), Vector4(2.72, -0.1, 0.6, 0.0), Vector4(2.98, -0.16, 0.0, 0.0), Vector4(3.35, -0.16, 0.0, 0.0)],
		&"turn_l": [Vector4(0.0, 0.1, 0.9, 0.0), Vector4(1.80, 0.1, 0.95, 0.0), Vector4(2.28, 0.15, 0.35, 0.0), Vector4(2.50, 0.20, 0.0, 0.0), Vector4(3.35, 0.20, 0.0, 0.0)],
		&"knee_r": [Vector4(0.0, -0.15, 0.1, 1.0), Vector4(1.72, -0.15, 0.0, 1.0), Vector4(2.12, -0.10, -0.6, 1.0), Vector4(2.50, -0.10, -0.4, 1.0), Vector4(2.98, -0.08, 0.1, 1.0)],
		&"knee_l": [Vector4(0.0, 0.15, 0.1, 1.0), Vector4(1.90, 0.15, 0.1, 1.0), Vector4(2.28, 0.50, 0.4, 1.0), Vector4(2.60, 0.12, 0.1, 1.0)],
		&"hand_l": [Vector4(0.0, 0.25, 0.055, 0.045), Vector4(2.24, 0.25, 0.055, 0.045), Vector4(2.52, 0.17, 0.585, ends + 0.02), Vector4(2.90, 0.17, 0.640, ends + 0.02)],
		&"hand_r": [Vector4(0.0, -0.25, 0.055, 0.060), Vector4(2.52, -0.25, 0.055, 0.060)],
		&"hold_l": [Vector4(0.0, 0.0, 0.2, 0.9), Vector4(0.32, 1.0, 0.12, 0.6), Vector4(2.62, 1.0, 0.25, 0.0), Vector4(3.02, 0.0, 0.35, 0.0)],
		&"hold_r": [Vector4(0.0, 0.0, 0.2, 0.9), Vector4(0.16, 0.0, 0.2, 0.9), Vector4(0.48, 1.0, 0.12, 0.6), Vector4(2.42, 1.0, 0.12, 0.0), Vector4(2.84, 0.0, 0.35, 0.15), Vector4(3.35, 0.0, 0.35, 0.0)],
		&"point_l": [Vector4(0.0, -0.30, 0.0, 1.0), Vector4(2.24, -0.30, 0.0, 1.0), Vector4(2.52, -0.45, -0.35, 1.0)],
		&"point_r": [Vector4(0.0, 0.30, 0.0, 1.0)],
		&"palm_l": [Vector4(0.0, 0.0, -1.0, 0.0)],
		&"palm_r": [Vector4(0.0, 0.0, -1.0, 0.0)],
		&"elbow_l": [Vector4(0.0, 0.7, 0.5, -0.8), Vector4(1.0, 0.8, 0.5, -0.8), Vector4(1.5, 0.6, -0.1, -0.9)],
		&"elbow_r": [Vector4(0.0, -0.7, 0.5, -0.8), Vector4(1.0, -0.8, 0.5, -0.8), Vector4(1.5, -0.6, -0.1, -0.9)]}
	a.steps = [Vector2(2.50, 0.0), Vector2(2.98, 1.0)]
	return a

## Gathers herself at the edge of the pool and goes: down with her arms back, then up onto her toes with them flung ahead.
static func leap(frame: Transform3D, yaw: float) -> Act:
	var a: Act = Act.new()
	a.name = &"leap"
	a.frame = frame
	a.yaw = yaw
	a.length = 0.72
	a.tracks = {
		&"hips": [Vector4(0.0, 0.0, 0.885, 0.0), Vector4(0.36, 0.0, 0.600, -0.10), Vector4(0.44, 0.0, 0.600, -0.09), Vector4(0.72, 0.0, 0.955, 0.17)],
		&"lean": [Vector4(0.0, 0.0, 0.0, 0.0), Vector4(0.38, 0.62, 0.0, 0.0), Vector4(0.72, 0.10, 0.0, 0.0)],
		&"back": [Vector4(0.0, 0.0, 0.0, 0.0), Vector4(0.38, 0.22, 0.0, 0.0), Vector4(0.72, -0.10, 0.0, 0.0)],
		&"head": [Vector4(0.0, 0.0, 0.0, 0.0), Vector4(0.38, -0.30, 0.0, 0.0), Vector4(0.72, -0.05, 0.0, 0.0)],
		&"foot_l": [Vector4(0.0, 0.11, 0.094, -0.01), Vector4(0.50, 0.11, 0.094, -0.01), Vector4(0.72, 0.11, 0.200, 0.05)],
		&"foot_r": [Vector4(0.0, -0.11, 0.094, -0.03), Vector4(0.50, -0.11, 0.094, -0.03), Vector4(0.72, -0.11, 0.200, 0.03)],
		&"turn_l": [Vector4(0.0, 0.10, 0.0, 0.0), Vector4(0.50, 0.10, 0.0, 0.0), Vector4(0.72, 0.10, 0.95, 0.5)],
		&"turn_r": [Vector4(0.0, -0.10, 0.0, 0.0), Vector4(0.50, -0.10, 0.0, 0.0), Vector4(0.72, -0.10, 0.95, 0.5)],
		&"hand_l": [Vector4(0.0, 0.25, 0.86, 0.05), Vector4(0.34, 0.34, 0.86, -0.46), Vector4(0.44, 0.34, 0.86, -0.46), Vector4(0.60, 0.33, 0.98, 0.42), Vector4(0.72, 0.30, 1.62, 0.44)],
		&"hand_r": [Vector4(0.0, -0.25, 0.86, 0.05), Vector4(0.34, -0.34, 0.86, -0.46), Vector4(0.44, -0.34, 0.86, -0.46), Vector4(0.60, -0.33, 0.98, 0.42), Vector4(0.72, -0.30, 1.62, 0.44)],
		&"hold_l": [Vector4(0.0, 0.0, 0.3, 0.0), Vector4(0.20, 1.0, 0.25, 0.3)],
		&"hold_r": [Vector4(0.0, 0.0, 0.3, 0.0), Vector4(0.20, 1.0, 0.25, 0.3)],
		&"point_l": [Vector4(0.0, 0.0, -1.0, 0.1), Vector4(0.38, 0.1, -0.7, -0.7), Vector4(0.60, 0.0, -0.1, 1.0), Vector4(0.72, 0.1, 1.0, 0.4)],
		&"point_r": [Vector4(0.0, 0.0, -1.0, 0.1), Vector4(0.38, -0.1, -0.7, -0.7), Vector4(0.60, 0.0, -0.1, 1.0), Vector4(0.72, -0.1, 1.0, 0.4)],
		&"palm_l": [Vector4(0.0, -1.0, 0.0, 0.0), Vector4(0.72, -1.0, 0.0, 0.2)],
		&"palm_r": [Vector4(0.0, 1.0, 0.0, 0.0), Vector4(0.72, 1.0, 0.0, 0.2)]}
	return a

## Over the rim of the hot tub. She sits down sideways on the rim with a hand behind her, swings her legs up and over
## it as she turns, lets them down into the water, and slides in onto the bench with both hands on the rim.
## frame: on the deck under where she will sit, facing the middle. rim: height, and its inner and outer edge, behind her.
## plan: how she will sit there (see Person), turned into this frame; side: 1 if she comes from her own left.
static func into_tub(frame: Transform3D, yaw: float, rim: Vector3, hips: Vector3, ankles: Array[Vector3], lean: float, curl: float) -> Act:
	var a: Act = Act.new()
	a.name = &"tub"
	a.frame = frame
	a.yaw = yaw
	a.length = 4.2
	var h: float = 0.094
	var top: float = rim.x
	var mid: float = (rim.y + rim.z) * 0.5
	var on: float = top + 0.095                    # hips when she sits on the rim
	var out: float = rim.z - 0.17                  # and where she stood
	var start: float = SIDEWAYS
	# Feet about her hips as she turns on the rim: how far round she is, how far out they are and how high.
	var swing: Callable = func(t: float, turn: float, far: float, high: float, side: float) -> Vector4:
		var way: Vector3 = Basis(Vector3.UP, turn) * Vector3(side, 0.0, far)
		return Vector4(t, way.x, high, mid + 0.03 + way.z)
	a.stands = Vector3(BESIDE, 0.0, out)
	a.tracks = {
		&"hips": [Vector4(0.0, BESIDE, 0.885, out), Vector4(0.16, BESIDE - 0.02, 0.875, out + 0.02), Vector4(0.80, 0.02, on, mid - 0.02), Vector4(1.10, 0.02, on - 0.012, mid - 0.02), Vector4(1.75, 0.0, on, mid + 0.03), Vector4(2.45, 0.0, on, mid + 0.06),
			Vector4(2.75, 0.0, on - 0.01, mid + 0.10), Vector4(3.15, 0.0, lerpf(on, hips.y, 0.45), lerpf(mid, hips.z, 0.80)), Vector4(3.60, hips.x, hips.y - 0.01, hips.z), Vector4(4.2, hips.x, hips.y, hips.z)],
		&"lean": [Vector4(0.0, 0.0, 0.0, start), Vector4(0.45, 0.42, 0.0, start), Vector4(0.90, 0.02, 0.0, start), Vector4(1.12, -0.10, 0.0, start - 0.05), Vector4(1.70, -0.30, 0.0, 0.85), Vector4(2.25, -0.16, 0.0, 0.05), Vector4(2.75, 0.22, 0.0, 0.0), Vector4(3.15, 0.20, 0.0, 0.0), Vector4(3.75, lean, 0.0, 0.0), Vector4(4.2, lean, 0.0, 0.0)],
		&"back": [Vector4(0.0, 0.0, 0.0, 0.0), Vector4(0.45, 0.35, 0.0, 0.0), Vector4(1.0, 0.18, 0.0, 0.0), Vector4(1.70, 0.40, 0.0, 0.0), Vector4(2.75, 0.32, 0.0, 0.0), Vector4(3.75, curl, 0.0, 0.0), Vector4(4.2, curl, 0.0, 0.0)],
		&"head": [Vector4(0.0, 0.0, 0.0, 0.0), Vector4(0.45, 0.10, -0.5, 0.0), Vector4(1.0, 0.15, -0.3, 0.0), Vector4(1.70, 0.20, -0.1, 0.0), Vector4(2.6, 0.30, 0.0, 0.0), Vector4(3.3, 0.05, 0.0, 0.0), Vector4(4.2, 0.0, 0.0, 0.0)],
		# The leg nearer the rim goes first, the other a moment after.
		&"foot_r": [Vector4(0.0, BESIDE + 0.05, h, out + 0.09), Vector4(1.10, BESIDE + 0.05, h, out + 0.09), swing.call(1.42, start - 0.18, 0.50, top + 0.24, -0.08), swing.call(1.78, 0.72, 0.60, top + 0.30, -0.09), swing.call(2.12, 0.05, 0.56, top + 0.12, -0.09), swing.call(2.55, 0.0, 0.40, top - 0.30, -0.10),
			Vector4(3.10, ankles[1].x, ankles[1].y - 0.02, ankles[1].z), Vector4(4.2, ankles[1].x, ankles[1].y, ankles[1].z)],
		&"foot_l": [Vector4(0.0, BESIDE + 0.08, h, out - 0.11), Vector4(1.24, BESIDE + 0.08, h, out - 0.11), swing.call(1.60, start - 0.18, 0.50, top + 0.18, 0.09), swing.call(1.98, 0.70, 0.60, top + 0.30, 0.09), swing.call(2.34, 0.05, 0.56, top + 0.12, 0.09), swing.call(2.78, 0.0, 0.40, top - 0.30, 0.10),
			Vector4(3.30, ankles[0].x, ankles[0].y - 0.02, ankles[0].z), Vector4(4.2, ankles[0].x, ankles[0].y, ankles[0].z)],
		&"turn_l": [Vector4(0.0, start + 0.15, 0.0, 0.0), Vector4(1.24, start + 0.15, 0.0, 0.0), Vector4(1.60, start - 0.1, 0.45, 0.0), Vector4(2.34, 0.10, 0.35, 0.0), Vector4(3.30, 0.12, 0.32, 0.0), Vector4(4.2, 0.24, 0.32, 0.0)],
		&"turn_r": [Vector4(0.0, start - 0.15, 0.0, 0.0), Vector4(1.10, start - 0.15, 0.0, 0.0), Vector4(1.42, start - 0.2, 0.45, 0.0), Vector4(2.12, -0.05, 0.35, 0.0), Vector4(3.10, -0.12, 0.32, 0.0), Vector4(4.2, -0.24, 0.32, 0.0)],
		&"hand_r": [Vector4(0.0, -0.36, top + 0.045, mid - 0.02), Vector4(2.05, -0.36, top + 0.045, mid - 0.02), Vector4(3.25, -0.36, top + 0.045, mid + 0.06), Vector4(4.2, -0.36, top + 0.045, mid + 0.10)],
		&"hand_l": [Vector4(0.0, 0.36, top + 0.045, mid + 0.02), Vector4(2.25, 0.36, top + 0.045, mid + 0.02), Vector4(3.25, 0.36, top + 0.045, mid + 0.06), Vector4(4.2, 0.36, top + 0.045, mid + 0.10)],
		&"hold_r": [Vector4(0.0, 0.0, 0.3, 0.0), Vector4(0.62, 1.0, 0.12, 0.2), Vector4(3.45, 1.0, 0.12, 0.2), Vector4(4.0, 0.0, 0.3, 0.6)],
		&"hold_l": [Vector4(0.0, 0.0, 0.3, 0.0), Vector4(1.20, 0.0, 0.3, 0.45), Vector4(1.95, 0.0, 0.3, 0.70), Vector4(2.35, 1.0, 0.12, 0.2), Vector4(3.45, 1.0, 0.12, 0.2), Vector4(4.0, 0.0, 0.3, 0.6)],
		&"point_r": [Vector4(0.0, -0.8, -0.1, 0.5), Vector4(2.4, -0.55, -0.15, 0.8)],
		&"point_l": [Vector4(0.0, 0.55, -0.15, 0.8)],
		&"palm_l": [Vector4(0.0, 0.0, -1.0, 0.0)],
		&"palm_r": [Vector4(0.0, 0.0, -1.0, 0.0)],
		&"elbow_l": [Vector4(0.0, 0.7, 0.0, -0.8)],
		&"elbow_r": [Vector4(0.0, -0.7, 0.0, -0.8)]}
	a.steps = []
	return a
