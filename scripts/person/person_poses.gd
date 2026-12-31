class_name PersonPoses
extends RefCounted
## The poses that no capture could cover, because they depend on the thing she is using:
## sitting on this chair, riding this flume, swimming, falling and climbing out of the pool.
## Each one writes straight onto the body, in figure space.

const BREAST_HANDS: Array[Vector4] = [ # time, ahead, out, below, from the breastbone
	Vector4(0.0, 0.50, 0.07, 0.05), Vector4(0.10, 0.48, 0.14, 0.05), Vector4(0.22, 0.34, 0.38, 0.10), Vector4(0.35, 0.06, 0.28, 0.22), Vector4(0.45, 0.10, 0.07, 0.19), Vector4(0.62, 0.42, 0.05, 0.09), Vector4(0.74, 0.50, 0.06, 0.05), Vector4(1.0, 0.50, 0.07, 0.05)]
const BREAST_FEET: Array[Vector4] = [ # time, behind, out, below, from each hip
	Vector4(0.0, 0.79, -0.01, 0.03), Vector4(0.28, 0.78, 0.0, 0.05), Vector4(0.46, 0.36, 0.05, -0.05), Vector4(0.56, 0.50, 0.27, 0.08), Vector4(0.67, 0.74, 0.12, 0.10), Vector4(0.76, 0.79, -0.01, 0.05), Vector4(1.0, 0.79, -0.01, 0.03)]

## Ways to meet the water: sitting, off the end of a slide; feet first and straight, holding her nose; hugging her knees.
enum Plunge { NONE, SEATED, STRAIGHT, TUCKED }

var body: PersonBody
var _still: Array[Quaternion] = []

func _init(b: PersonBody) -> void:
	body = b
	for i: int in b.bank.bones.size():
		_still.append(Quaternion.IDENTITY)

## Starts from the resting figure, tipped forward by lean about the hips.
func fresh(pelvis: Vector3, lean: float = 0.0, roll: float = 0.0, yaw: float = 0.0) -> void:
	_still[0] = Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, lean) * Quaternion(Vector3.BACK, roll)
	body.compose(_still, pelvis)

## Curls the back forward (or back, below 0), shared along the spine. side leans, twist turns.
func spine(curl: float, side: float = 0.0, twist: float = 0.0) -> void:
	for part: Array in [[&"spine1", 0.30], [&"spine2", 0.36], [&"spine3", 0.34]]:
		var frame: Quaternion = body.way(part[0])
		var k: float = part[1]
		body.turn(part[0], frame * Quaternion(Vector3.UP, twist * k) * Quaternion(Vector3.RIGHT, curl * k) * Quaternion(Vector3.BACK, side * k) * frame.inverse())

## Turns the head on the neck, in the chest's own terms.
func nod(pitch: float, yaw: float = 0.0, roll: float = 0.0) -> void:
	for part: Array in [[&"neck", 0.28], [&"neck2", 0.24], [&"head", 0.48]]:
		var frame: Quaternion = body.way(part[0])
		var k: float = part[1]
		body.turn(part[0], frame * Quaternion(Vector3.UP, yaw * k) * Quaternion(Vector3.RIGHT, pitch * k) * Quaternion(Vector3.BACK, roll * k) * frame.inverse())

static func keyed(keys: Array[Vector4], at: float) -> Vector3:
	at = fposmod(at, 1.0)
	for i: int in keys.size() - 1:
		if at <= keys[i + 1].x:
			var a: Vector4 = keys[i]
			var b: Vector4 = keys[i + 1]
			var t: float = smoothstep(0.0, 1.0, (at - a.x) / (b.x - a.x))
			return Vector3(a.y, a.z, a.w).lerp(Vector3(b.y, b.z, b.w), lerpf((at - a.x) / (b.x - a.x), t, 0.7))
	return Vector3(keys[-1].y, keys[-1].z, keys[-1].w)

func _legs(side: int, ankle: Vector3, knee: Vector3, point: float, facing: Quaternion) -> void:
	body.reach_foot(side, ankle, facing * Quaternion(Vector3.RIGHT, point), 1.0, knee)

## Puts her on a seat. t: 0 standing, 1 sat. s: where things are, see Seat shapes in person.gd.
## The figure stands where her feet will rest, with the seat behind her.
## give: how far her weight has sunk her just now, as it does for a moment after she lands.
func sit(t: float, s: Dictionary, rising: bool, sway: Vector2, give: float = 0.0) -> void:
	var hips: Vector3 = s["hips"]
	var stood: Vector3 = Vector3(0.0, body.rest[0].y - 0.012, -0.01)
	var back: float = smoothstep(0.0, 0.80, t)
	# Getting up, her chest goes forward over her feet before anything leaves the seat.
	var down: float = smoothstep(0.10, 1.0, t) if not rising else smoothstep(0.0, 0.80, t)
	var at: Vector3 = Vector3(lerpf(stood.x, hips.x, back), lerpf(stood.y, hips.y, down), lerpf(stood.z, hips.z, back))
	# The hips swing back before they drop.
	at.y -= 0.03 * sin(PI * t) * (1.0 if not rising else 1.0 - smoothstep(0.6, 0.8, t))
	if s.get("soft", false):
		at.y -= maxf(give, -0.004)
	# She folds forward over her feet to keep her balance, then opens out against the back of the seat.
	var fold: float = sin(PI * clampf(t * 1.06, 0.0, 1.0)) * (0.80 if rising else 0.66)
	var lean: float = lerpf(0.0, s["lean"], smoothstep(0.45, 1.0, t))
	fresh(at, fold * 0.55 + lean * 0.75 - 0.10 * smoothstep(0.5, 1.0, t), sway.x * 0.3)
	spine(fold * 0.65 + (s["slump"] as float) * t + lean * 0.25 + give * 5.0, sway.x, sway.y)
	nod(-fold * 0.75 - lean * 0.45 - (s["slump"] as float) * 0.6 * t - give * 2.5)
	var ankles: Array = s["ankles"]
	var turns: Array = s["turns"]
	var knees: Array = s["knees"]
	for k: int in 2:
		var stand: Vector3 = Vector3(PersonGait.STANCE[k].x, body.ankle_height, PersonGait.STANCE[k].z - 0.12)
		var late: float = smoothstep(0.62, 1.0, t) if s["lifts"] else 0.0
		if s["aside"] and not s["long"]:
			# Round into a place at a table: one foot, then the other.
			var first: bool = ((ankles[k] as Vector3).x > 0.0) == (k == 0)
			late = smoothstep(0.02, 0.42, t) if first else smoothstep(0.40, 0.85, t)
		var ankle: Vector3
		if s["lifts"]:
			ankle = stand.lerp(ankles[k], late)
			ankle.y += (0.07 if s["aside"] else 0.02) * sin(PI * late)
		else:
			ankle = stand.lerp(ankles[k], smoothstep(0.0, 1.0, t))
			ankle.y += 0.02 * sin(PI * t)
		body.reach_foot(k, ankle, Quaternion.IDENTITY.slerp(turns[k], late if s["lifts"] else t), 1.0, Vector3(0.0, 0.25, 1.0).lerp(knees[k], t))
	var wrists: Array = s["wrists"]
	var fingers: Array = s["fingers"]
	var palms: Array = s["palms"]
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		# On the way her hands find her thighs, or the arms of the chair.
		var thigh: Vector3 = body.at(&"thigh_l" if k == 0 else &"thigh_r").lerp(body.knee_of(k), 0.62) + Vector3(side * 0.02, 0.085, 0.0)
		# She pushes off with them: they stay on the arms of a chair until she is well up.
		var keep: float = smoothstep(0.55, 1.0, t) if not (rising and s["armed"][k]) else smoothstep(0.30, 0.58, t)
		var goal: Vector3 = thigh.lerp(wrists[k], keep) if not s["braced"] else (wrists[k] as Vector3)
		var w: float = smoothstep(0.05, 0.45, t)
		# Before that, and after it, they hang.
		var loose: Vector3 = body.at(&"upperarm_l" if k == 0 else &"upperarm_r") + Vector3(side * 0.045, -body.arm_length * 0.985, 0.045)
		body.reach_hand(k, loose.lerp(goal, w), Vector3(side * lerpf(0.3, 0.9, w), -0.5 * w, -0.7), 1.0)
		body.aim_hand(k, Vector3(0.0, -1.0, 0.12).lerp(fingers[k], w), Vector3(-side, 0.0, -0.15).lerp(palms[k], w), 1.0)
	body.curl[0] = lerpf(0.42, s["curl"], t)
	body.curl[1] = body.curl[0]

## Lying back down a flume. steep: 0 to 1; thrill: arms go up; sway: thrown sideways by the bends.
func ride(steep: float, thrill: float, sway: float, clock: float) -> void:
	var recline: float = lerpf(0.50, 0.78, steep)
	fresh(Vector3(0.0, 0.125, 0.0), -recline, sway * 0.18)
	spine(0.46, -sway * 0.40, 0.0)
	nod(recline * 0.42 - 0.12, sway * 0.12)
	var rattle: float = sin(clock * 13.0) * 0.006
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		var far: Vector3 = Vector3(side * 0.085 + sway * 0.05, 0.115 + rattle * side + 0.03 * steep, 0.80)
		_legs(k, far, Vector3(side * 0.12, 1.0, 0.1), 0.05, Quaternion(Vector3.RIGHT, -0.85) * Quaternion(Vector3.UP, side * 0.12))
		var low: Vector3 = Vector3(side * 0.33 + sway * 0.03, 0.25 + rattle, 0.02)
		var shoulder: Vector3 = body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
		var high: Vector3 = shoulder + Vector3(side * (0.20 + 0.05 * sin(clock * 5.0 + side)), 0.40, 0.06 + 0.06 * sin(clock * 6.3 + side * 2.0))
		body.reach_hand(k, low.lerp(high, thrill), Vector3(side, -0.35, -0.4), 1.0)
		body.aim_hand(k, Vector3(side * 0.25, -0.1, 1.0).lerp(Vector3(side * 0.25, 1.0, 0.1), thrill), Vector3(side * 0.2, -1.0, 0.0).lerp(Vector3(0.0, 0.1, 1.0), thrill), 1.0)
		body.curl[k] = lerpf(0.55, 0.12, thrill)
		body.splay[k] = thrill * 0.8

## In water. eye: where her eyes are, in figure space. going: 0 treading water to 1 swimming. tip: how far
## forward she lies, 0 upright. stroke and paddle are phases. under: beneath the surface.
func swim(eye: Vector3, going: float, tip: float, stroke: float, paddle: float, roll: float, under: float) -> void:
	var breath: float = smoothstep(0.20, 0.38, stroke) * (1.0 - smoothstep(0.42, 0.62, stroke)) * going * (1.0 - under)
	var lean: float = lerpf(0.16, tip - breath * 0.32, going)
	fresh(Vector3(0.0, 0.89, 0.0), lean, roll)
	spine(lerpf(0.10, -0.16 - breath * 0.22, going), -roll * 0.3, 0.05 * sin(paddle * TAU) * (1.0 - going))
	# Head up to breathe and look ahead, down in the glide.
	var gaze: float = lerpf(-0.10, -lean * lerpf(0.42, 0.68, maxf(breath, 0.35 * (1.0 - under))), going)
	nod(gaze)
	var up: Vector3 = Quaternion(Vector3.RIGHT, lean) * Vector3.UP
	var front: Vector3 = Quaternion(Vector3.RIGHT, lean) * Vector3.BACK
	var head_eye: Vector3 = body.at(&"head") + body.way(&"head") * Vector3(0.0, 0.034, 0.09)
	body.shift(eye - head_eye)
	var chest: Vector3 = (body.at(&"upperarm_l") + body.at(&"upperarm_r")) * 0.5
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		var h: Vector3 = keyed(BREAST_HANDS, stroke)
		var reach: Vector3 = chest + up * h.x + Vector3(side * h.y, 0.0, 0.0) + front * h.z
		# Treading water: hands draw flat figures of eight just under the surface.
		var a: float = paddle * TAU + (PI if k == 1 else 0.0) * 0.15
		var scull: Vector3 = chest + Vector3(side * (0.34 + 0.11 * sin(a)), -0.20 + 0.025 * sin(a * 2.0), 0.24 + 0.05 * cos(a))
		body.reach_hand(k, scull.lerp(reach, going), (Vector3(side, -0.6, -0.4)).lerp(Vector3(side, 0.0, 0.0) + front * 0.25 - up * 0.2, going), 1.0)
		var pull: float = smoothstep(0.08, 0.20, stroke) * (1.0 - smoothstep(0.36, 0.46, stroke))
		var fingers: Vector3 = (Vector3(side * 0.6, 0.0, 0.8)).lerp(up + Vector3(side * 0.7 * pull, 0.0, 0.0) + front * 0.7 * pull, going)
		var palm: Vector3 = Vector3(side * 0.35 * cos(a), -1.0, 0.0).lerp(front * (1.0 - pull) - up * pull + Vector3(side * 0.4 * pull, 0.0, 0.0), going)
		body.aim_hand(k, fingers, palm, 1.0)
		body.curl[k] = 0.10
		body.splay[k] = 0.15
		body.thumb[k] = 0.12
		var hip: Vector3 = body.at(&"thigh_l" if k == 0 else &"thigh_r")
		var f: Vector3 = keyed(BREAST_FEET, stroke)
		var kick: Vector3 = hip - up * f.x + Vector3(side * (0.005 + f.y), 0.0, 0.0) + front * f.z
		var b: float = paddle * TAU * 0.9 + (PI if k == 1 else 0.0)
		var tread: Vector3 = hip + Vector3(side * (0.11 + 0.10 * sin(b)), -0.60 + 0.07 * cos(b), 0.05 + 0.14 * cos(b))
		var folded: float = smoothstep(0.30, 0.44, stroke) * (1.0 - smoothstep(0.54, 0.66, stroke))
		var knee: Vector3 = Vector3(side * 0.45, 0.1, 1.0).lerp(front + Vector3(side * 0.55 * folded, 0.0, 0.0), going)
		var toes: float = lerpf(0.75, lerpf(1.05, -0.1, folded), going)
		body.reach_foot(k, tread.lerp(kick, going), Quaternion(Vector3.RIGHT, lean * going + toes) * Quaternion(Vector3.UP, side * lerpf(0.25, 0.1 + 0.7 * folded, going)), 1.0, knee)

## Off the ground. rise: metres a second, up. ready: how near the ground is, 0 to 1. Works on whatever pose she left in.
func airborne(rise: float, ready: float, time: float, flail: float) -> void:
	var fall: float = clampf(-rise / 5.0, 0.0, 1.0)
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		var hip: Vector3 = body.at(&"thigh_l" if k == 0 else &"thigh_r")
		var tuck: float = lerpf(0.10, 0.17, 1.0 - fall) + (0.05 if k == 1 else 0.0)
		var ankle: Vector3 = hip + Vector3(side * 0.035, -body.leg_length + tuck - 0.05 * ready, (-0.13 if k == 1 else 0.05) * (1.0 - ready))
		var w: float = smoothstep(0.0, 0.16, time)
		body.reach_foot(k, ankle, Quaternion(Vector3.RIGHT, lerpf(0.55, 0.15, ready)), w, Vector3(side * 0.12, 0.0, 1.0))
		var shoulder: Vector3 = body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
		var a: float = time * 9.0 + side * 1.2
		var out: Vector3 = shoulder + Vector3(side * (0.30 + 0.12 * fall), lerpf(-0.30, -0.02, fall) + 0.12 * flail * sin(a), 0.12 + 0.14 * flail * cos(a))
		body.reach_hand(k, out, Vector3(side * 0.6, -0.5, -0.8), w * 0.8)
		body.curl[k] = 0.2

## Falling a long way. Her arms go round to keep her upright and her legs run on in the air. wild: how much of that.
## ready: 1 when she has the ground in sight and reaches for it with her feet, her knees soft and her arms coming down.
func tumble(time: float, wild: float, ready: float) -> void:
	fresh(Vector3(0.0, lerpf(0.90, 0.905, ready), 0.0), 0.10 * sin(time * 5.2) * wild + 0.10 * ready, 0.07 * sin(time * 4.1 + 0.8) * wild)
	spine(lerpf(-0.10 * wild, 0.16, ready), 0.10 * sin(time * 4.1) * wild, 0.12 * sin(time * 5.2) * wild)
	nod(lerpf(0.30, 0.45, ready))
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		var hip: Vector3 = body.at(&"thigh_l" if k == 0 else &"thigh_r")
		var a: float = time * 8.6 + (PI if k == 1 else 0.0)
		var runs: Vector3 = Vector3(side * 0.05, -0.60 + 0.10 * cos(a), 0.10 + 0.24 * sin(a))
		var hangs: Vector3 = Vector3(side * 0.05, -0.70, 0.06 if k == 0 else -0.10)
		var reaches: Vector3 = Vector3(side * 0.045, -0.765, 0.07 if k == 0 else 0.0)
		var ankle: Vector3 = hip + hangs.lerp(runs, wild).lerp(reaches, ready)
		body.reach_foot(k, ankle, Quaternion(Vector3.RIGHT, lerpf(0.55 + 0.35 * sin(a - 0.8) * wild, 0.32, ready)), 1.0, Vector3(side * 0.14, 0.1, 1.0))
		var shoulder: Vector3 = body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
		var b: float = time * 10.5 + (1.9 if k == 1 else 0.0)
		var hung: Vector3 = Vector3(side * 0.36, -0.10, 0.14)
		var round_: Vector3 = Vector3(side * (0.30 + 0.05 * cos(b)), 0.06 + 0.27 * sin(b), 0.10 + 0.24 * cos(b))
		var down: Vector3 = Vector3(side * 0.32, -0.04, 0.26)
		body.reach_hand(k, shoulder + hung.lerp(round_, wild).lerp(down, ready), Vector3(side * 0.5, -0.6, -0.7), 1.0)
		body.aim_hand(k, Vector3(side * 0.9, 0.25 + 0.4 * sin(b) * wild, 0.35), Vector3(0.0, -0.9, 0.35), 1.0)
		body.curl[k] = 0.14
		body.splay[k] = 0.7 * wild + 0.4 * ready

## On her way down into water. u: 0 as she leaves whatever she was on, 1 as she meets the water.
func plunge(how: Plunge, u: float, time: float) -> void:
	match how:
		Plunge.SEATED:
			_plunge_seated(u, time)
		Plunge.TUCKED:
			_plunge_tucked(u)
		_:
			_plunge_straight(u, time)

## Thrown off the lip of the slide with her legs out ahead of her and her arms up.
func _plunge_seated(u: float, time: float) -> void:
	var late: float = smoothstep(0.5, 1.1, u)
	# She leaves the slide sitting: what carries her was under her seat, and is under her feet by the time she is in.
	fresh(Vector3(0.0, lerpf(0.01, 0.50, smoothstep(0.0, 1.15, u)), 0.0), lerpf(-0.62, -0.30, late))
	spine(0.42)
	nod(lerpf(0.16, 0.30, late))
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		var kick: float = 0.07 * sin(time * 15.0 + side * 1.4) * (1.0 - late)
		var hip: Vector3 = body.at(&"thigh_l" if k == 0 else &"thigh_r")
		var far: Vector3 = Vector3(side * 0.05, 0.12 + kick, 0.70).lerp(Vector3(side * 0.02, -0.34, 0.50), late)
		body.reach_foot(k, hip + far, Quaternion(Vector3.RIGHT, lerpf(-0.45, 0.35, late)), 1.0, Vector3(side * 0.15, 1.0, 0.35))
		var shoulder: Vector3 = body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
		var high: Vector3 = shoulder + Vector3(side * (0.22 + 0.04 * sin(time * 11.0 + side)), 0.38, 0.10 + 0.06 * sin(time * 13.0 + side * 2.0))
		body.reach_hand(k, high.lerp(shoulder + Vector3(side * 0.40, 0.08, 0.16), late), Vector3(side, -0.35, -0.4), 1.0)
		body.aim_hand(k, Vector3(side * 0.35, 1.0, 0.1).lerp(Vector3(side, 0.35, 0.3), late), Vector3(0.0, 0.1, 1.0), 1.0)
		body.curl[k] = 0.10
		body.splay[k] = 0.8

## Up with everything stretched, then feet together, toes down, and a hand to her nose.
func _plunge_straight(u: float, time: float) -> void:
	var late: float = smoothstep(0.35, 0.80, u)
	fresh(Vector3(0.0, 0.897, 0.0), lerpf(0.02, -0.06, late))
	spine(lerpf(-0.22, 0.04, late))
	nod(lerpf(-0.10, 0.16, late))
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		var hip: Vector3 = body.at(&"thigh_l" if k == 0 else &"thigh_r")
		# One leg trails while she rises.
		var early: Vector3 = Vector3(side * 0.03, -0.66, 0.06) if k == 0 else Vector3(side * 0.03, -0.58, -0.30)
		var last: Vector3 = Vector3(-side * 0.045, -0.765, -0.01 if k == 0 else 0.05)
		body.reach_foot(k, hip + early.lerp(last, late), Quaternion(Vector3.RIGHT, lerpf(0.75, 1.15, late)), 1.0, Vector3(side * 0.08, 0.0, 1.0))
		body.splay[k] = 0.6 * (1.0 - late)
		body.curl[k] = 0.12
	var shoulder_l: Vector3 = body.at(&"upperarm_l")
	body.reach_hand(0, shoulder_l + Vector3(0.14, 0.42, 0.10).lerp(Vector3(0.30, 0.30, -0.02), late) + Vector3(0.0, 0.0, 0.03 * sin(time * 9.0)), Vector3(1.0, -0.2, -0.5), 1.0)
	body.aim_hand(0, Vector3(0.25, 1.0, 0.1), Vector3(-0.3, 0.0, 1.0), 1.0)
	var head: Quaternion = body.way(&"head")
	var nose: Vector3 = body.at(&"head") + head * Vector3(0.0, 0.012, 0.128)
	var shoulder_r: Vector3 = body.at(&"upperarm_r")
	body.reach_hand(1, (shoulder_r + Vector3(-0.14, 0.42, 0.10)).lerp(nose + head * Vector3(-0.075, -0.070, 0.055), late), Vector3(-1.0, -0.8, 0.1), 1.0)
	body.aim_hand(1, Vector3(-0.25, 1.0, 0.1).lerp(head * Vector3(0.62, 0.70, -0.42), late), Vector3(0.3, 0.0, 1.0).lerp(head * Vector3(0.55, -0.35, -0.75), late), 1.0)
	body.curl[1] = lerpf(0.12, 0.62, late)

## Knees up to her chest, and her arms round them.
func _plunge_tucked(u: float) -> void:
	var tuck: float = smoothstep(0.16, 0.52, u)
	fresh(Vector3(0.0, lerpf(0.897, 0.70, tuck), 0.0), lerpf(0.0, 0.10, tuck))
	spine(lerpf(-0.20, 0.72, tuck))
	nod(lerpf(-0.10, 0.10, tuck))
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		var hip: Vector3 = body.at(&"thigh_l" if k == 0 else &"thigh_r")
		var early: Vector3 = Vector3(side * 0.03, -0.70, 0.05 if k == 0 else -0.14)
		body.reach_foot(k, hip + early.lerp(Vector3(-side * 0.02, -0.16, 0.24), tuck), Quaternion(Vector3.RIGHT, lerpf(0.8, 0.25, tuck)), 1.0, Vector3(side * 0.10, 1.0 * tuck, 1.0))
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		var shoulder: Vector3 = body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
		var shin: Vector3 = body.knee_of(k).lerp(body.ankle_of(k), 0.34) + Vector3(side * 0.055, 0.0, 0.075)
		var high: Vector3 = shoulder + Vector3(side * 0.16, 0.42, 0.10)
		body.reach_hand(k, high.lerp(shin, tuck), Vector3(side, -0.35, -0.2), 1.0)
		body.aim_hand(k, Vector3(side * 0.25, 1.0, 0.1).lerp(Vector3(-side, -0.25, 0.25), tuck), Vector3(-side * 0.3, 0.0, 1.0).lerp(Vector3(-side * 0.15, 0.0, -1.0), tuck), 1.0)
		body.curl[k] = lerpf(0.12, 0.55, tuck)
		body.splay[k] = 0.6 * (1.0 - tuck)

## Both hands up over her face and back across her hair. u: 0 to 1.
func wipe(u: float, much: float) -> void:
	var w: float = smoothstep(0.0, 0.20, u) * (1.0 - smoothstep(0.78, 1.0, u)) * much
	if w < 0.002:
		return
	var head: Quaternion = body.way(&"head")
	var at: Vector3 = body.at(&"head")
	# From her chin up to her brow, over the crown and down behind.
	var over: Array = [Vector4(0.0, 0.075, -0.115, 0.135), Vector4(0.22, 0.070, -0.095, 0.150), Vector4(0.45, 0.090, 0.045, 0.150), Vector4(0.62, 0.115, 0.120, 0.075), Vector4(0.80, 0.125, 0.095, -0.030), Vector4(1.0, 0.150, 0.0, -0.040)]
	var place: Vector3 = PersonActs.along(over, u)
	var back: float = smoothstep(0.30, 0.75, u)
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		body.reach_hand(k, at + head * Vector3(side * place.x, place.y, place.z), Vector3(side, -0.25, 0.2), w)
		body.aim_hand(k, head * Vector3(-side * 0.42, 1.0, -0.10).lerp(Vector3(-side * 0.50, 0.35, -0.80), back), head * Vector3(-side * 0.35, 0.0, -1.0).lerp(Vector3(-side * 0.50, -0.80, -0.30), back), w)
		body.curl[k] = lerpf(body.curl[k], 0.22, w)
