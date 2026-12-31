class_name PersonLadder
extends RefCounted
## Up a ladder and off over the top of it, worked out rung by rung for any number of them. Played backwards it is the
## way down again: she backs out through the top, finds the first rung with a foot, and climbs down facing it.
##
## A foot and the hand across from it move together, two rungs at a time, while the other two hold her.

## How long a rung takes her when nothing hurries her.
const RUNG_TIME: float = 0.46
## When both hands are on it and she takes her first foot off the ground, and how long she takes over the top.
const TAKES: float = 0.62
const OVER: float = 1.75
## How far her hips are from the rungs, and how far over the floor at the top she comes to stand.
const HANGS: float = 0.37
const ENDS: float = 0.62
const STARTS: float = 0.50
## The hands' rungs are this many above the foot she stands on.
const HIGH: int = 5

## The ladder as a set of numbers: rungs, how far apart, how thick; half: how far from the middle its sides are where she
## goes through between them at the top, and thick: how thick they are.
class Shape:
	var rungs: int = 20
	var step: float = 0.30
	var rung: float = 0.0155
	var half: float = 0.33
	var thick: float = 0.021

	func _init(rungs_: int, step_: float) -> void:
		rungs = rungs_
		step = step_

	func height() -> float:
		return rungs * step

## frame: on the ground under the rungs, facing the wall.
static func act(frame: Transform3D, yaw: float, of: Shape) -> PersonActs.Act:
	var a: PersonActs.Act = PersonActs.Act.new()
	a.name = &"ladder"
	a.frame = frame
	a.yaw = yaw
	a.stands = Vector3(0.0, 0.0, -STARTS)
	a.sounds_both_ways = true
	var top: float = of.height()
	var last: float = TAKES + of.rungs * RUNG_TIME
	a.length = last + OVER
	var t: Dictionary[StringName, Array] = {}
	t[&"hips"] = [Vector4(0.0, 0.0, 0.885, -STARTS), Vector4(TAKES, 0.02, 0.872, -STARTS + 0.06)]
	t[&"lean"] = [Vector4(0.0, 0.0, 0.0, 0.0), Vector4(TAKES, 0.10, 0.0, 0.0)]
	t[&"back"] = [Vector4(0.0, 0.0, 0.0, 0.0), Vector4(TAKES, -0.04, 0.0, 0.0)]
	t[&"head"] = [Vector4(0.0, 0.0, 0.0, 0.0), Vector4(0.30, -0.28, 0.0, 0.0), Vector4(last - RUNG_TIME * 3.0, -0.26, 0.0, 0.0), Vector4(last, 0.04, 0.0, 0.0), Vector4(last + 0.6, 0.22, 0.0, 0.0), Vector4(a.length, 0.0, 0.0, 0.0)]
	for k: int in 2:
		_limbs(t, k, of, last)
	# Her weight goes over to the foot that holds, and the push comes once the other has found its rung.
	for j: int in of.rungs:
		var at: float = TAKES + j * RUNG_TIME
		var to: float = 1.0 if _foot(j) == 1 else -1.0
		var low: float = _hips(j, of)
		var high: float = _hips(j + 1, of)
		t[&"hips"].append(Vector4(at + 0.42 * RUNG_TIME, to * 0.030, lerpf(low, high, 0.26), -_hangs(j + 0.4)))
		t[&"hips"].append(Vector4(at + RUNG_TIME, to * 0.012, high, -_hangs(j + 1.0)))
		t[&"lean"].append(Vector4(at + 0.42 * RUNG_TIME, 0.12, -to * 0.050, to * 0.05))
		t[&"back"].append(Vector4(at + 0.42 * RUNG_TIME, 0.02, to * 0.06, -to * 0.05))
	# Over the top: a foot on the floor, then the other past it, and the first up beside it.
	t[&"hips"].append_array([Vector4(last + 0.42, -0.02, top + 0.70, -0.13), Vector4(last + 0.78, 0.02, top + 0.830, 0.16), Vector4(last + 1.20, 0.01, top + 0.868, 0.47), Vector4(a.length, 0.0, top + 0.885, ENDS)])
	t[&"lean"].append_array([Vector4(last, 0.16, 0.0, 0.0), Vector4(last + 0.42, 0.34, 0.03, 0.0), Vector4(last + 0.78, 0.24, -0.02, 0.0), Vector4(last + 1.25, 0.06, 0.0, 0.0), Vector4(a.length, 0.0, 0.0, 0.0)])
	t[&"back"].append_array([Vector4(last, 0.04, 0.0, 0.0), Vector4(last + 0.42, 0.18, 0.0, 0.0), Vector4(last + 1.25, 0.04, 0.0, 0.0), Vector4(a.length, 0.0, 0.0, 0.0)])
	a.tracks = t
	for j: int in of.rungs:
		a.steps.append(Vector2(TAKES + (j + 0.66) * RUNG_TIME, float(_foot(j))))
	return a

## Which foot goes up in a step, and which hand: the one across from it.
static func _foot(j: int) -> int:
	return 1 if j % 2 == 0 else 0

## How high her hips are with a step about to begin: over the foot that stays, and not up yet while that is on the ground.
static func _hips(j: int, of: Shape) -> float:
	return (j - 1) * of.step + 0.846 if j > 1 else 0.872 + 0.012 * j

static func _hangs(j: float) -> float:
	return lerpf(STARTS - 0.06, HANGS, smoothstep(0.0, 1.6, j))

static func _limbs(t: Dictionary[StringName, Array], k: int, of: Shape, last: float) -> void:
	var s: String = "_l" if k == 0 else "_r"
	var side: float = 1.0 if k == 0 else -1.0
	var top: float = of.height()
	var ankle: float = 0.088 + of.rung
	# --- The foot. The ball of it is on the rung.
	var foot: Array = [Vector4(0.0, side * 0.10, 0.094, -STARTS - 0.02)]
	var turn: Array = [Vector4(0.0, side * 0.10, 0.0, 0.0)]
	var knee: Array = [Vector4(0.0, side * 0.10, 0.1, 1.0), Vector4(TAKES + RUNG_TIME, side * 0.38, 0.1, 1.0)]
	# --- The hand across from the other foot.
	var hand: Array = []
	var hold: Array = [Vector4(0.0, 0.0, 0.35, 0.0)]
	var point: Array = [Vector4(0.0, 0.0, 0.75, 0.75)]
	var palm: Array = [Vector4(0.0, 0.0, -0.6, 0.75)]
	var elbow: Array = [Vector4(0.0, side * 0.55, -0.9, -0.35)]
	# Straight up to where they are wanted: one of them has no need to move in the first step.
	var first: int = HIGH if _foot(0) != k else HIGH - 1
	hand.append(_on_rung(0.0, k, first, of, 0.0))
	hold.append(Vector4(0.12 + 0.12 * k, 0.0, 0.10, 0.25))
	hold.append(Vector4(0.46 + 0.10 * k, 1.0, 0.85, 0.0))
	for j: int in of.rungs:
		var at: float = TAKES + j * RUNG_TIME
		if _foot(j) == k:
			var from: float = ankle + (j - 1) * of.step if j > 0 else 0.094
			var to: float = ankle + (j + 1) * of.step
			var z: float = -0.095 if j > 1 else -STARTS - 0.02
			if j == 1:
				from = 0.094
			foot.append(Vector4(at + 0.06 * RUNG_TIME, side * 0.10, from, z))
			foot.append(Vector4(at + 0.36 * RUNG_TIME, side * 0.125, lerpf(from, to, 0.55), minf(-0.225, lerpf(z, -0.225, 0.8))))
			foot.append(Vector4(at + 0.56 * RUNG_TIME, side * 0.110, to + 0.035, -0.165))
			foot.append(Vector4(at + 0.70 * RUNG_TIME, side * 0.10, to, -0.095))
			turn.append(Vector4(at + 0.06 * RUNG_TIME, side * 0.10, 0.10, 0.0))
			turn.append(Vector4(at + 0.34 * RUNG_TIME, side * 0.14, 0.42, 0.0))
			turn.append(Vector4(at + 0.70 * RUNG_TIME, side * 0.10, -0.04, 0.0))
		else:
			var was: float = _reach(j + HIGH - 2, of)
			var next: float = _reach(j + HIGH, of)
			if j > 0 and next > was + 0.01:
				var up: Vector4 = _on_rung(at + 0.10 * RUNG_TIME, k, j + HIGH - 2, of, 1.0)
				var there: Vector4 = _on_rung(at + 0.66 * RUNG_TIME, k, j + HIGH, of, 0.0)
				hand.append(up)
				hand.append(Vector4(at + 0.40 * RUNG_TIME, lerpf(up.y, there.y, 0.6), lerpf(up.z, there.z, 0.62), minf(up.w, there.w) - 0.075))
				hand.append(there)
				hold.append(Vector4(at + 0.06 * RUNG_TIME, 1.0, 0.85, 0.0))
				hold.append(Vector4(at + 0.30 * RUNG_TIME, 1.0, 0.25, 0.0))
				hold.append(Vector4(at + 0.56 * RUNG_TIME, 1.0, 0.30, 0.0))
				hold.append(Vector4(at + 0.74 * RUNG_TIME, 1.0, 0.85, 0.0))
				point.append(_fingers(at + 0.10 * RUNG_TIME, k, j + HIGH - 2, of, 1.0))
				point.append(_fingers(at + 0.66 * RUNG_TIME, k, j + HIGH, of, 0.0))
				palm.append(_palm(at + 0.10 * RUNG_TIME, k, j + HIGH - 2, of, 1.0))
				palm.append(_palm(at + 0.66 * RUNG_TIME, k, j + HIGH, of, 0.0))
	# --- Off at the top.
	knee.append(Vector4(last, side * 0.38, 0.1, 1.0))
	knee.append(Vector4(last + 0.7, side * 0.12, 0.1, 1.0))
	var floor_: float = top + 0.094
	if _foot(of.rungs) == k:
		var low: float = ankle + (of.rungs - 1) * of.step
		foot.append_array([Vector4(last + 0.04, side * 0.10, low, -0.095), Vector4(last + 0.22, side * 0.11, top + 0.12, -0.13), Vector4(last + 0.38, side * 0.10, top + 0.19, 0.12), Vector4(last + 0.56, side * 0.10, floor_, 0.30),
			Vector4(last + 0.92, side * 0.10, floor_, 0.30), Vector4(last + 1.08, side * 0.10, floor_ + 0.05, 0.34), Vector4(last + 1.34, side * 0.105, floor_ + 0.08, 0.50), Vector4(last + 1.56, side * 0.10, floor_, ENDS - 0.03)])
		turn.append_array([Vector4(last + 0.04, side * 0.10, 0.10, 0.0), Vector4(last + 0.22, side * 0.10, 0.45, 0.0), Vector4(last + 0.56, side * 0.10, 0.0, 0.0), Vector4(last + 0.86, side * 0.10, 0.0, 0.0), Vector4(last + 1.06, side * 0.10, 0.55, 0.45), Vector4(last + 1.56, side * 0.10, 0.0, 0.0)])
	else:
		foot.append_array([Vector4(last + 0.60, side * 0.10, ankle + top, -0.095), Vector4(last + 0.80, side * 0.105, floor_ + 0.12, 0.10), Vector4(last + 1.08, side * 0.10, floor_, ENDS - 0.01)])
		turn.append_array([Vector4(last + 0.44, side * 0.10, 0.0, 0.0), Vector4(last + 0.66, side * 0.10, 0.55, 0.3), Vector4(last + 1.08, side * 0.10, 0.0, 0.0)])
	# The hands run along the sides as she goes through between them, and let go behind her.
	var end: Vector4 = hand[hand.size() - 1]
	var along: float = 0.0 if _foot(of.rungs) == k else 0.12
	hand.append(Vector4(last + 0.36 + along, end.y, end.z, end.w))
	hand.append(Vector4(last + 0.74 + along, end.y + side * 0.03, top + 1.075, 0.03))
	hand.append(Vector4(last + 1.02 + along, end.y + side * 0.03, top + 1.085, 0.14))
	hold.append_array([Vector4(last + 0.30 + along, 1.0, 0.85, 0.0), Vector4(last + 0.42 + along, 1.0, 0.55, 0.0), Vector4(last + 0.98 + along, 1.0, 0.40, 0.0), Vector4(last + 1.36 + along, 0.0, 0.35, 0.0)])
	var held: Vector4 = point[point.size() - 1]
	point.append_array([Vector4(last + 0.36 + along, held.y, held.z, held.w), Vector4(last + 0.74 + along, side * 0.1, 0.10, 1.0)])
	held = palm[palm.size() - 1]
	palm.append_array([Vector4(last + 0.36 + along, held.y, held.z, held.w), Vector4(last + 0.74 + along, side * 0.35, -1.0, 0.0)])
	elbow.append_array([Vector4(last, side * 0.55, -0.9, -0.35), Vector4(last + 0.8, side * 0.5, -0.5, -0.9)])
	t[StringName("foot" + s)] = foot
	t[StringName("turn" + s)] = turn
	t[StringName("knee" + s)] = knee
	t[StringName("hand" + s)] = hand
	t[StringName("hold" + s)] = hold
	t[StringName("point" + s)] = point
	t[StringName("palm" + s)] = palm
	t[StringName("elbow" + s)] = elbow

## How high a hand holds that has got to a rung. Beyond the last there are only the sides, and they don't go on for ever.
static func _reach(rung: int, of: Shape) -> float:
	return minf(rung * of.step, of.height() + (0.84 if rung % 2 == 0 else 0.74))

## Where a wrist is that holds a rung, or a side above the last of them. late: 0 as she takes it, 1 as she lets it go.
static func _on_rung(time: float, k: int, rung: int, of: Shape, late: float) -> Vector4:
	var side: float = 1.0 if k == 0 else -1.0
	var bar: Vector3 = Vector3(side * 0.155, _reach(rung, of), 0.0)
	var thick: float = of.rung
	if rung > of.rungs:
		bar.x = side * of.half
		thick = of.thick
	var f: Vector4 = _fingers(0.0, k, rung, of, late)
	var p: Vector4 = _palm(0.0, k, rung, of, late)
	var wrist: Vector3 = bar - Vector3(f.y, f.z, f.w).normalized() * 0.078 - Vector3(p.y, p.z, p.w).normalized() * (0.018 + thick)
	return Vector4(time, wrist.x, wrist.y, wrist.z)

static func _fingers(time: float, k: int, rung: int, of: Shape, late: float) -> Vector4:
	if rung > of.rungs:
		return Vector4(time, 0.12 if k == 1 else -0.12, 0.25, 1.0)
	var up: float = lerpf(0.95, 0.15, late)
	return Vector4(time, 0.0, sin(up), cos(up))

static func _palm(time: float, k: int, rung: int, of: Shape, late: float) -> Vector4:
	if rung > of.rungs:
		return Vector4(time, 1.0 if k == 0 else -1.0, 0.0, 0.12)
	var up: float = lerpf(0.95, 0.15, late)
	return Vector4(time, 0.0, -cos(up), sin(up))
