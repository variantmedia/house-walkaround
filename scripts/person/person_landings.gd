class_name PersonLandings
extends RefCounted
## Coming down from a height: low on her feet with a hand to the floor, or over her shoulder and up again if she comes
## in fast, or right under in water she can stand in. In the space of PersonActs: z is the way she was going.

## How far a roll takes her.
const ROLLS: float = 2.30
## In the water: when her head comes up again.
const SURFACES: float = 1.04
## This long before the end of either landing she can go straight on into a run.
const RUNS_ON: float = 0.32

## She takes it in her knees. hard: 0 for a drop as high as she is, 1 for one from a roof. hand: there is floor to put one on.
static func crouch(frame: Transform3D, yaw: float, hard: float, hand: bool) -> PersonActs.Act:
	var a: PersonActs.Act = PersonActs.Act.new()
	a.name = &"landing"
	a.frame = frame
	a.yaw = yaw
	var low: float = lerpf(0.56, 0.35, hard)
	var stays: float = lerpf(0.24, 0.52, hard)
	var up: float = stays + lerpf(0.42, 0.78, hard)
	a.length = up + 0.30
	a.tracks = {
		&"hips": [Vector4(0.0, 0.0, 0.885, 0.0), Vector4(0.09, 0.0, lerpf(0.66, 0.52, hard), -0.05), Vector4(0.19, 0.0, low, -0.13), Vector4(stays, 0.0, low + 0.02, -0.12), Vector4(lerpf(stays, up, 0.5), 0.0, lerpf(low, 0.885, 0.52), -0.05), Vector4(up, 0.0, 0.872, 0.0), Vector4(a.length, 0.0, 0.885, 0.0)],
		&"ground": [Vector4(0.0, 0.0, 0.0, 0.0)],
		&"lean": [Vector4(0.0, 0.0, 0.0, 0.0), Vector4(0.10, lerpf(0.35, 0.50, hard), 0.0, 0.0), Vector4(0.21, lerpf(0.55, 0.92, hard), 0.05 * hard, 0.0), Vector4(stays, lerpf(0.50, 0.86, hard), 0.04 * hard, 0.0), Vector4(lerpf(stays, up, 0.5), lerpf(0.36, 0.55, hard), 0.0, 0.0), Vector4(up, 0.04, 0.0, 0.0), Vector4(a.length, 0.0, 0.0, 0.0)],
		&"back": [Vector4(0.0, 0.0, 0.0, 0.0), Vector4(0.23, lerpf(0.22, 0.42, hard), 0.0, -0.18 * hard), Vector4(stays, lerpf(0.18, 0.30, hard), 0.0, -0.14 * hard), Vector4(up, 0.05, 0.0, 0.0), Vector4(a.length, 0.0, 0.0, 0.0)],
		# Her chin goes down with the shock of it, then she looks up to see where she is.
		&"head": [Vector4(0.0, 0.25, 0.0, 0.0), Vector4(0.20, 0.30, 0.0, 0.0), Vector4(stays, -0.42 * hard - 0.15, 0.0, 0.0), Vector4(lerpf(stays, up, 0.5), -0.30 * hard - 0.10, 0.0, 0.0), Vector4(up, 0.0, 0.0, 0.0)],
		&"foot_l": [Vector4(0.0, 0.11, 0.094, 0.0), Vector4(0.05, 0.155, 0.094, 0.04), Vector4(up - 0.02, 0.155, 0.094, 0.04), Vector4(up + 0.10, 0.13, 0.135, 0.0), Vector4(up + 0.22, 0.105, 0.094, -0.02), Vector4(a.length, 0.105, 0.094, -0.02)],
		&"foot_r": [Vector4(0.0, -0.11, 0.094, 0.0), Vector4(0.05, -0.150, 0.094, -0.06 - 0.05 * hard), Vector4(a.length, -0.150, 0.094, -0.06 - 0.05 * hard)],
		&"turn_l": [Vector4(0.0, 0.1, 0.5, 0.0), Vector4(0.06, 0.28, 0.0, 0.0), Vector4(up, 0.28, 0.0, 0.0), Vector4(up + 0.10, 0.2, 0.2, 0.0), Vector4(up + 0.22, 0.12, 0.0, 0.0)],
		&"turn_r": [Vector4(0.0, -0.1, 0.5, 0.0), Vector4(0.06, -0.28, 0.0, 0.0)],
		&"knee_l": [Vector4(0.0, 0.1, 0.1, 1.0), Vector4(0.2, 0.55, 0.2, 1.0), Vector4(stays, 0.55, 0.2, 1.0), Vector4(up, 0.12, 0.1, 1.0)],
		&"knee_r": [Vector4(0.0, -0.1, 0.1, 1.0), Vector4(0.2, -0.62, 0.2, 1.0), Vector4(stays, -0.62, 0.2, 1.0), Vector4(up, -0.12, 0.1, 1.0)],
		&"hold_l": [Vector4(0.0, 0.0, 0.2, 0.9), Vector4(0.20, 0.0, 0.2, 1.0), Vector4(stays, 0.0, 0.25, 0.85), Vector4(up, 0.0, 0.35, 0.0)]}
	if hand:
		var goes: float = stays - 0.04
		a.tracks[&"hand_r"] = [Vector4(0.0, -0.36, 0.62, 0.30), Vector4(0.17, -0.150, 0.052, 0.285), Vector4(goes, -0.150, 0.052, 0.285), Vector4(goes + 0.22, -0.24, 0.30, 0.22)]
		a.tracks[&"hold_r"] = [Vector4(0.0, 0.0, 0.2, 0.9), Vector4(0.13, 1.0, 0.10, 0.6), Vector4(goes, 1.0, 0.10, 0.5), Vector4(goes + 0.32, 0.0, 0.35, 0.1), Vector4(up, 0.0, 0.35, 0.0)]
		a.tracks[&"point_r"] = [Vector4(0.0, 0.0, -0.8, 0.6), Vector4(0.15, 0.15, 0.0, 1.0), Vector4(goes, 0.15, 0.0, 1.0), Vector4(goes + 0.2, 0.0, -1.0, 0.4)]
		a.tracks[&"palm_r"] = [Vector4(0.0, 0.0, -1.0, 0.0), Vector4(goes, 0.0, -1.0, 0.0), Vector4(goes + 0.2, 0.7, -0.4, -0.4)]
		a.tracks[&"elbow_r"] = [Vector4(0.0, -0.8, 0.2, -0.5)]
	else:
		a.tracks[&"hold_r"] = [Vector4(0.0, 0.0, 0.2, 0.9), Vector4(0.20, 0.0, 0.2, 1.0), Vector4(stays, 0.0, 0.25, 0.85), Vector4(up, 0.0, 0.35, 0.0)]
	a.steps = [Vector2(0.04, 0.0), Vector2(0.05, 1.0), Vector2(up + 0.22, 0.0)]
	return a

## The middle of the ball she makes of herself, and where her hips are in it, as up and forward.
const BALL: float = 0.345
## How much higher that is as she goes round, from her shoulders to her seat: she is no wheel.
const BUMPS: Array[float] = [0.06, 0.05, -0.05, -0.13, -0.165, -0.105, -0.045, -0.005, 0.02, 0.02, 0.0]
const HIPS: Vector2 = Vector2(-0.205, -0.165)

## Feet, hands, over one shoulder, round and up onto her feet again without stopping.
static func roll(frame: Transform3D, yaw: float) -> PersonActs.Act:
	var a: PersonActs.Act = PersonActs.Act.new()
	a.name = &"roll"
	a.frame = frame
	a.yaw = yaw
	a.length = 1.36
	var t: Dictionary[StringName, Array] = {
		&"hips": [Vector4(0.0, 0.0, 0.885, 0.0), Vector4(0.10, 0.0, 0.560, 0.17), Vector4(0.20, 0.0, 0.520, 0.36)],
		&"ground": [Vector4(0.0, 0.0, 0.0, 0.0)],
		&"lean": [Vector4(0.0, 0.05, 0.0, 0.0), Vector4(0.10, 0.75, 0.0, 0.0), Vector4(0.20, 1.55, 0.0, 0.18)],
		&"back": [Vector4(0.0, 0.0, 0.0, 0.0), Vector4(0.14, 0.45, 0.0, 0.0), Vector4(0.30, 1.0, 0.0, 0.0), Vector4(0.66, 0.95, 0.0, 0.0), Vector4(0.86, 0.45, 0.0, 0.0), Vector4(1.20, 0.05, 0.0, 0.0), Vector4(1.36, 0.0, 0.0, 0.0)],
		&"head": [Vector4(0.0, 0.1, 0.0, 0.0), Vector4(0.20, 0.95, -0.30, 0.0), Vector4(0.42, 1.0, -0.30, 0.0), Vector4(0.64, 0.55, -0.15, 0.0), Vector4(0.84, -0.20, 0.0, 0.0), Vector4(1.20, 0.0, 0.0, 0.0)],
		&"foot_l": [Vector4(0.0, 0.11, 0.094, 0.03), Vector4(0.19, 0.11, 0.110, 0.05)],
		&"foot_r": [Vector4(0.0, -0.11, 0.094, -0.04), Vector4(0.21, -0.11, 0.120, 0.0)],
		&"turn_l": [Vector4(0.0, 0.1, 0.3, 0.0), Vector4(0.05, 0.1, 0.0, 0.0), Vector4(0.19, 0.1, 0.65, 0.3)],
		&"turn_r": [Vector4(0.0, -0.1, 0.3, 0.0), Vector4(0.05, -0.1, 0.0, 0.0), Vector4(0.21, -0.1, 0.70, 0.3)]}
	for k: int in 2:
		var s: String = "_l" if k == 0 else "_r"
		var side: float = 1.0 if k == 0 else -1.0
		t[StringName("knee" + s)] = [Vector4(0.0, side * 0.1, 0.1, 1.0), Vector4(0.2, side * 0.2, -0.4, 1.0)]
		t[StringName("hand" + s)] = [Vector4(0.0, side * 0.3, 0.70, 0.40), Vector4(0.15, side * 0.19, 0.055, 0.62), Vector4(0.27, side * 0.19, 0.055, 0.64)]
		t[StringName("hold" + s)] = [Vector4(0.0, 0.0, 0.2, 0.6), Vector4(0.11, 1.0, 0.1, 0.4), Vector4(0.76, 1.0, 0.45, 0.1), Vector4(0.98, 0.0, 0.35, 0.30), Vector4(1.30, 0.0, 0.35, 0.0)]
		t[StringName("point" + s)] = [Vector4(0.0, 0.0, -0.8, 0.6), Vector4(0.15, -side * 0.35, 0.0, 1.0), Vector4(0.27, -side * 0.35, 0.0, 1.0)]
		t[StringName("palm" + s)] = [Vector4(0.0, 0.0, -1.0, 0.2), Vector4(0.27, 0.0, -1.0, 0.0)]
		t[StringName("elbow" + s)] = [Vector4(0.0, side * 0.9, 0.1, -0.4), Vector4(0.27, side * 1.0, 0.5, 0.0)]
	# Round, with everything kept where it is in the ball.
	var count: int = 11
	for i: int in count:
		var u: float = i / (count - 1.0)
		var time: float = lerpf(0.31, 0.72, u)
		var round_: float = lerpf(2.45, TAU - 0.10, u)
		var middle: Vector2 = Vector2(BALL + BUMPS[i], lerpf(0.72, 1.78, u))
		var hips: Vector2 = middle + _turned(HIPS, round_)
		t[&"hips"].append(Vector4(time, 0.0, hips.x, hips.y))
		t[&"lean"].append(Vector4(time, round_, 0.0, 0.34 * sin(PI * lerpf(0.25, 1.0, u))))
		for k: int in 2:
			var s: String = "_l" if k == 0 else "_r"
			var side: float = 1.0 if k == 0 else -1.0
			var folds: float = smoothstep(0.0, 0.30, u)
			var ankle: Vector2 = middle + _turned(Vector2(lerpf(-0.44, -0.245, folds), lerpf(-0.10, 0.115 - 0.03 * k, folds)), round_)
			t[StringName("foot" + s)].append(Vector4(time, side * 0.095, maxf(ankle.x, 0.10), ankle.y))
			t[StringName("turn" + s)].append(Vector4(time, side * 0.05, round_ + 0.35 * (1.0 - smoothstep(0.75, 1.0, u)) + 0.10, 0.0))
			var knee: Vector2 = _turned(Vector2(0.55, 1.0), round_)
			t[StringName("knee" + s)].append(Vector4(time, side * 0.22, knee.x, knee.y))
			if u >= 0.2:
				var shin: Vector2 = middle + _turned(Vector2(-0.045, 0.265), round_)
				t[StringName("hand" + s)].append(Vector4(time, side * 0.17, maxf(shin.x, 0.05), shin.y))
				var along: Vector2 = _turned(Vector2(-0.35, 0.5), round_)
				t[StringName("point" + s)].append(Vector4(time, -side * 0.7, along.x, along.y))
				var flat: Vector2 = _turned(Vector2(-0.15, -1.0), round_)
				t[StringName("palm" + s)].append(Vector4(time, -side * 0.2, flat.x, flat.y))
				var out: Vector2 = _turned(Vector2(-0.3, -0.2), round_)
				t[StringName("elbow" + s)].append(Vector4(time, side, out.x, out.y))
	# Onto her feet, over them, and a step on.
	var stood: float = t[&"foot_r"][t[&"foot_r"].size() - 1].w
	t[&"hips"].append_array([Vector4(0.84, 0.0, 0.310, stood - 0.10), Vector4(1.04, 0.0, 0.660, stood + 0.10), Vector4(1.22, 0.0, 0.860, ROLLS - 0.06), Vector4(1.36, 0.0, 0.885, ROLLS)])
	t[&"lean"].append_array([Vector4(0.84, TAU + 0.62, 0.0, 0.0), Vector4(1.04, TAU + 0.42, 0.0, 0.0), Vector4(1.24, TAU + 0.05, 0.0, 0.0), Vector4(1.36, TAU, 0.0, 0.0)])
	t[&"foot_r"].append_array([Vector4(0.76, -0.105, 0.094, stood), Vector4(0.98, -0.105, 0.094, stood), Vector4(1.12, -0.11, 0.19, stood + 0.13), Vector4(1.26, -0.10, 0.094, ROLLS + 0.02)])
	var left: float = t[&"foot_l"][t[&"foot_l"].size() - 1].w
	t[&"foot_l"].append_array([Vector4(0.76, 0.105, 0.094, left), Vector4(1.16, 0.105, 0.094, left), Vector4(1.26, 0.105, 0.14, lerpf(left, ROLLS, 0.5)), Vector4(1.36, 0.105, 0.094, ROLLS - 0.03)])
	t[&"turn_r"].append_array([Vector4(0.78, -0.12, TAU, 0.0), Vector4(0.96, -0.12, TAU, 0.0), Vector4(1.10, -0.10, TAU + 0.45, 0.2), Vector4(1.26, -0.10, TAU, 0.0)])
	t[&"turn_l"].append_array([Vector4(0.78, 0.12, TAU, 0.0), Vector4(1.10, 0.12, TAU, 0.0), Vector4(1.25, 0.10, TAU + 0.45, 0.2), Vector4(1.36, 0.10, TAU, 0.0)])
	for k: int in 2:
		var s: String = "_l" if k == 0 else "_r"
		var side: float = 1.0 if k == 0 else -1.0
		t[StringName("knee" + s)].append(Vector4(0.90, side * 0.25, 0.2, 1.0))
		t[StringName("knee" + s)].append(Vector4(1.20, side * 0.10, 0.1, 1.0))
	a.tracks = t
	a.steps = [Vector2(0.04, 0.0), Vector2(0.05, 1.0), Vector2(0.77, 1.0), Vector2(1.26, 1.0), Vector2(1.36, 0.0)]
	return a

## A point in the ball, up and forward, once it has gone round this far.
static func _turned(p: Vector2, by: float) -> Vector2:
	return Vector2(p.x * cos(by) - p.y * sin(by), p.x * sin(by) + p.y * cos(by))

## Right to the bottom of a tub in a heap, a moment down there among the bubbles, and up with a push. deep: how deep it is.
## frame: on the bottom.
static func plunge(frame: Transform3D, yaw: float, deep: float) -> PersonActs.Act:
	var a: PersonActs.Act = PersonActs.Act.new()
	a.name = &"dunk"
	a.frame = frame
	a.yaw = yaw
	a.length = 1.50
	var low: float = clampf(deep - 1.12, 0.22, 0.40)
	var bows: float = lerpf(0.95, 0.45, smoothstep(1.05, 1.5, deep))
	a.tracks = {
		&"hips": [Vector4(0.0, 0.0, 0.885, 0.0), Vector4(0.12, 0.0, 0.620, -0.05), Vector4(0.30, 0.0, low + 0.03, -0.10), Vector4(0.52, 0.0, low, -0.10), Vector4(0.80, 0.0, 0.52, -0.06), Vector4(SURFACES, 0.0, 0.80, 0.0), Vector4(1.24, 0.0, 0.950, 0.02), Vector4(1.50, 0.0, 0.93, 0.0)],
		&"ground": [Vector4(0.0, 0.0, 0.0, 0.0)],
		&"lean": [Vector4(0.0, 0.0, 0.0, 0.0), Vector4(0.30, bows, 0.05, 0.0), Vector4(0.52, bows, 0.05, 0.0), Vector4(SURFACES, 0.12, 0.0, 0.0), Vector4(1.24, -0.08, 0.0, 0.0), Vector4(1.50, 0.0, 0.0, 0.0)],
		&"back": [Vector4(0.0, 0.1, 0.0, 0.0), Vector4(0.34, 0.62, 0.0, 0.0), Vector4(0.56, 0.55, 0.0, 0.0), Vector4(SURFACES, 0.0, 0.0, 0.0), Vector4(1.24, -0.12, 0.0, 0.0), Vector4(1.50, 0.0, 0.0, 0.0)],
		&"head": [Vector4(0.0, 0.2, 0.0, 0.0), Vector4(0.34, 0.40, 0.0, 0.0), Vector4(0.66, 0.0, 0.0, 0.0), Vector4(SURFACES, -0.40, 0.0, 0.0), Vector4(1.26, -0.30, 0.0, 0.0), Vector4(1.50, 0.0, 0.0, 0.0)],
		&"foot_l": [Vector4(0.0, 0.10, 0.094, 0.02), Vector4(0.06, 0.13, 0.094, 0.05), Vector4(1.00, 0.13, 0.094, 0.05), Vector4(1.26, 0.12, 0.150, 0.03), Vector4(1.50, 0.12, 0.150, 0.03)],
		&"foot_r": [Vector4(0.0, -0.10, 0.094, -0.02), Vector4(0.06, -0.13, 0.094, -0.03), Vector4(1.00, -0.13, 0.094, -0.03), Vector4(1.26, -0.12, 0.165, -0.06), Vector4(1.50, -0.12, 0.165, -0.06)],
		&"turn_l": [Vector4(0.0, 0.1, 0.4, 0.0), Vector4(0.08, 0.2, 0.0, 0.0), Vector4(0.94, 0.2, 0.0, 0.0), Vector4(1.24, 0.1, 0.75, 0.3)],
		&"turn_r": [Vector4(0.0, -0.1, 0.4, 0.0), Vector4(0.08, -0.2, 0.0, 0.0), Vector4(0.94, -0.2, 0.0, 0.0), Vector4(1.24, -0.1, 0.75, 0.3)],
		&"knee_l": [Vector4(0.0, 0.2, 0.2, 1.0), Vector4(0.3, 0.45, 0.3, 1.0), Vector4(1.1, 0.12, 0.1, 1.0)],
		&"knee_r": [Vector4(0.0, -0.2, 0.2, 1.0), Vector4(0.3, -0.45, 0.3, 1.0), Vector4(1.1, -0.12, 0.1, 1.0)]}
	for k: int in 2:
		var s: String = "_l" if k == 0 else "_r"
		var side: float = 1.0 if k == 0 else -1.0
		# The water holds her arms up as she goes down, and she pushes on it to come up.
		a.tracks[StringName("hand" + s)] = [Vector4(0.0, side * 0.30, 0.95, 0.25), Vector4(0.20, side * 0.42, 1.02, 0.24), Vector4(0.44, side * 0.46, 0.98, 0.26), Vector4(0.66, side * 0.44, 1.00, 0.30), Vector4(SURFACES, side * 0.46, 0.80, 0.22), Vector4(1.28, side * 0.40, 1.16, 0.26), Vector4(1.50, side * 0.36, 1.20, 0.26)]
		a.tracks[StringName("hold" + s)] = [Vector4(0.0, 0.0, 0.2, 0.8), Vector4(0.16, 1.0, 0.12, 0.6)]
		a.tracks[StringName("point" + s)] = [Vector4(0.0, side * 0.5, 0.6, 0.4), Vector4(0.50, side * 0.6, 0.6, 0.5), Vector4(0.84, side * 0.6, 0.1, 0.8), Vector4(1.28, -side * 0.1, 0.4, 1.0)]
		a.tracks[StringName("palm" + s)] = [Vector4(0.0, 0.0, -0.6, 0.7), Vector4(0.84, 0.0, -1.0, 0.2), Vector4(1.28, -side * 0.6, -0.7, 0.2)]
		a.tracks[StringName("elbow" + s)] = [Vector4(0.0, side * 0.8, -0.4, -0.5)]
	return a
