class_name PersonGait
extends RefCounted
## Walking, running, standing and stepping. The strides are captured; where each foot
## lands is worked out here, on the ground that is really there, and it stays put until it lifts.

const LADDER: Array[StringName] = [&"stroll", &"walk", &"brisk", &"jog"]
const STEP_TIME: float = 0.40
## Where each foot goes when she stands: the ball of the foot, left foot first.
const STANCE: Array[Vector3] = [Vector3(0.108, 0.0, 0.075), Vector3(-0.100, 0.0, 0.040)]
const TOE_OUT: Array[float] = [0.20, -0.16]
## At ease, one foot is under her and the other rests a little out in front, turned out: across, ahead, turn.
const UNDER: Vector3 = Vector3(0.080, 0.105, 0.10)
const RESTING: Vector3 = Vector3(0.130, 0.165, 0.36)
## How much of what the actors did with the rest of themselves she keeps as she walks: 1 is all of it, 0 none. They
## strode about for a camera. Hips, back and arms are quieter here, and her feet go exactly where theirs went.
const KEEPS: Dictionary[StringName, float] = {
	&"pelvis": 0.52, &"spine1": 0.60, &"spine2": 0.60, &"spine3": 0.60, &"neck": 0.60, &"neck2": 0.60, &"head": 0.60,
	&"clavicle_l": 0.50, &"clavicle_r": 0.50, &"upperarm_l": 0.68, &"upperarm_r": 0.68, &"forearm_l": 0.60, &"forearm_r": 0.60,
	&"hand_l": 0.50, &"hand_r": 0.50}
## The same for where her hips go: across, up and down, and along.
const KEEPS_HIPS: Vector3 = Vector3(0.75, 0.62, 0.75)
## Hips this much lower in a walk, so that both legs reach the ground without her dipping to it at every step.
const SOFT_KNEES: float = 0.012
## Up or down a slope she takes shorter steps: this much shorter for each metre it rises in a metre.
const SHORTER: float = 1.3
## The heel of the foot behind her comes up as far as this, in radians, before her hips go down to it.
const HEEL_UP: float = 0.62
## Hips that have had to go down stay down up to this far for the next step, instead of bobbing at each one.
const STAY_LOW: float = 0.035
## A run needs more of it: this far back towards all.
const RUN_KEEPS: float = 0.55
## How bent the knee of the leg that carries her is, standing and in mid-stride.
const EASY_KNEE: float = 0.07

class Foot:
	var planted: bool = true
	var ball: Vector3 = Vector3.ZERO     ## in the world, on the ground
	var yaw: float = 0.0                 ## which way it points, in the world
	var slip: Vector3 = Vector3.ZERO     ## what is left of the difference between plant and stride
	var turn: float = 0.0
	var ground: float = 0.0
	var on: float = 0.0                  ## how high what it stands on is: the ground, or the edge of a stair that carries it
	var lift: float = 0.0
	var aim: float = 0.0
	var step: float = -1.0               ## progress of a step taken while standing, or -1
	var now: Vector3 = Vector3.ZERO      ## where that step has brought it, and which way it points there
	var now_yaw: float = 0.0
	var from: Vector3 = Vector3.ZERO
	var from_yaw: float = 0.0
	var tilt: Quaternion = Quaternion.IDENTITY
	var nudge: float = 0.0
	var held: Quaternion = Quaternion.IDENTITY
	var up: float = 0.0
	var begun: float = 0.0               ## how far through its swing it left the ground
	var again: float = -1.0              ## progress of putting it down anew in the middle of a stride, or -1
	var aside: Vector3 = Vector3.ZERO    ## how far it keeps to the side of whatever stands there
	var stood: Vector3 = Vector3.INF     ## the place that was worked out for, while she stands
	var stood_yaw: float = 0.0
	var snag: Vector3 = Vector3.ZERO     ## which way it has to go for the leg to be clear of what it is in, told by whoever feels that
	var moves: int = 0                   ## how often it has been moved for that since it was put here
	var pushed: Vector3 = Vector3.ZERO   ## how far it was moved round something on its way through the air, told by the same
	var went: Vector3 = Vector3.ZERO     ## and by how much the last time
	var askew: float = 0.0                ## and how much further out it turns for that
	var toe: Vector3 = Vector3.INF       ## where its toe was a frame ago, in the world, to know where it is going
	var over: float = 0.0                ## how much higher it swings, to be over what its toe is about to reach
	var fit: float = 0.0                 ## how much higher it goes than the stride has it, for its sole to meet the ground

var phase: float = 0.0
## 0 standing, 1 in full stride.
var moving: float = 0.0
var feet: Array[Foot] = [Foot.new(), Foot.new()]
var stride: float = 1.3
## On stairs: 0 to 1, and how deep each tread is. One stair a step at a walk, two at a run.
var stair: float = 0.0
var tread: float = 0.3
var contact: PackedFloat32Array = PackedFloat32Array([0, 0.55, 0.5, 0.55])
## Which leg carries her while she stands: -1 right to 1 left.
var weight: float = 0.6
## Which foot is set under her: 1 the left, -1 the right. Follows the weight, but not every time.
var stood: float = 1.0
## Her feet want a new place, even one close by.
var restless: bool = false
## 1 when she stands up straight on her legs, 0 when her knees are meant to be bent.
var tall: float = 1.0
var stand_clip: StringName = &"stand"
## How far apart and how turned her feet stand; a little different each time she settles.
var stance_shift: float = 0.0
## Where her feet go instead, when she leans on something: x, z and how far each turns out, or empty.
var placed: Array[Vector3] = []
## Where place_feet last put them, in figure space, for whoever moves her hips afterwards.
var ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var turns: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
## A planted foot further than this from where the stride has it is picked up and put down again, in this many seconds.
const FAR_OFF: float = 0.13
## In something by more than this, a foot is put down somewhere else.
const SNAG: float = 0.006
const AGAIN_TIME: float = 0.20

## Feels the ground that is drawn, where there is any to feel. Otherwise the feet go by what she bumps into.
var soles: PersonSoles

## Told when a foot comes down: which, and where.
var on_step: Callable = Callable()

var _body: PersonBody
var _bank: MotionBank
var _ground: Callable
var _a: Array[Quaternion] = []
var _b: Array[Quaternion] = []
var _stand_time: float = 0.0
var _was_moving: bool = false
var _pause: float = 0.0
var _hip_drop: float = 0.0
var _rise: float = 0.0
var _sole: Array[Vector3] = []
## How steep the ground is along her way, 0.1 for a metre in ten.
var _grade: float = 0.0
## This stride against the captured one: shorter steps swing the feet less.
var _reach: float = 1.0
## The strides as she walks them, by the bank they came from: clip -> [a pose for each frame, where the pelvis is].
static var _calmed: Dictionary[int, Dictionary] = {}
var _strides: Dictionary = {}

## ground: a function from a place in the world to {y, normal}, or an empty dictionary over nothing.
func _init(body: PersonBody, ground: Callable) -> void:
	_body = body
	_bank = body.bank
	_ground = ground
	for k: int in 2:
		_sole.append(body.rest[body.id[&"ball_l" if k == 0 else &"ball_r"]] - body.rest[body.id[&"foot_l" if k == 0 else &"foot_r"]])
	for i: int in _bank.bones.size():
		_a.append(Quaternion.IDENTITY)
		_b.append(Quaternion.IDENTITY)
	var key: int = _bank.get_instance_id()
	if not _calmed.has(key):
		_calmed[key] = {}
		for clip: StringName in LADDER:
			_calmed[key][clip] = _calm(clip)
	_strides = _calmed[key]

## One captured stride with less going on above the legs. Everything is drawn in towards its own middle over the stride,
## then each leg is bent again to put its foot back where it was.
func _calm(clip: StringName) -> Array:
	var count: int = _bank.clips[clip]["frames"]
	var bones: int = _bank.bones.size()
	var more: float = RUN_KEEPS if clip == LADDER[-1] else 0.0
	var poses: Array[Array] = []
	var roots: PackedVector3Array = PackedVector3Array()
	var middle: Vector3 = Vector3.ZERO
	for i: int in count:
		var pose_: Array[Quaternion] = []
		pose_.resize(bones)
		roots.append(_bank.sample(clip, i, pose_))
		poses.append(pose_)
		middle += roots[i] / count
	var means: Array[Quaternion] = []
	for b: int in bones:
		var sum: Quaternion = Quaternion(0.0, 0.0, 0.0, 0.0)
		for i: int in count:
			var q: Quaternion = poses[i][b]
			sum += q if q.dot(poses[0][b]) >= 0.0 else -q
		means.append(sum.normalized())
	for i: int in count:
		_body.compose(poses[i], roots[i])
		var ankle: Array[Vector3] = [_body.ankle_of(0), _body.ankle_of(1)]
		var foot: Array[Quaternion] = [_body.way(&"foot_l"), _body.way(&"foot_r")]
		var was: Quaternion = poses[i][0]
		for b: int in bones:
			if KEEPS.has(_bank.bones[b]):
				poses[i][b] = means[b].slerp(poses[i][b], lerpf(KEEPS[_bank.bones[b]], 1.0, more))
		# Her thighs hang from her hips, and are not to turn with them.
		for b: StringName in [&"thigh_l", &"thigh_r"]:
			var t: int = _bank.bones.find(b)
			poses[i][t] = (poses[i][0] as Quaternion).inverse() * was * poses[i][t]
		roots[i] = middle + (roots[i] - middle) * KEEPS_HIPS.lerp(Vector3.ONE, more) + Vector3.DOWN * SOFT_KNEES * (1.0 - more)
		_body.compose(poses[i], roots[i])
		for k: int in 2:
			_body.reach_foot(k, ankle[k], foot[k])
		_body.locals_of(poses[i])
	return [poses, roots]

## A calmed stride at a frame, as MotionBank.sample gives the captured one.
func _stride_at(clip: StringName, frame: float, out: Array[Quaternion]) -> Vector3:
	var roots: PackedVector3Array = _strides[clip][1]
	frame = fposmod(frame, roots.size())
	var a: int = int(frame) % roots.size()
	var b: int = (a + 1) % roots.size()
	var t: float = frame - floorf(frame)
	var x: Array[Quaternion] = _strides[clip][0][a]
	var y: Array[Quaternion] = _strides[clip][0][b]
	for i: int in x.size():
		out[i] = MotionBank.blend(x[i], y[i], t)
	return roots[a].lerp(roots[b], t)

## Where a foot goes when she stands, and how far it turns out.
func stance(k: int) -> Vector3:
	if not placed.is_empty():
		return Vector3(placed[k].x, 0.0, placed[k].y)
	var side: float = 1.0 if k == 0 else -1.0
	var free: float = clampf(0.5 - 0.5 * side * stood, 0.0, 1.0)
	var at: Vector3 = UNDER.lerp(RESTING, free)
	return Vector3(side * (at.x + 0.014 * stance_shift), 0.0, at.y + 0.035 * stance_shift * (free - 0.5) * 2.0)

func toe_out(k: int) -> float:
	if not placed.is_empty():
		return placed[k].z
	var side: float = 1.0 if k == 0 else -1.0
	return side * lerpf(UNDER.z, RESTING.z + 0.10 * stance_shift, clampf(0.5 - 0.5 * side * stood, 0.0, 1.0))

## Plants both feet afresh, for when she has been moved.
func reset(figure: Transform3D) -> void:
	moving = 0.0
	_was_moving = false
	_hip_drop = 0.0
	_rise = 0.0
	var yaw: float = figure.basis.get_euler().y
	for k: int in 2:
		var f: Foot = feet[k]
		f.planted = true
		f.step = -1.0
		f.slip = Vector3.ZERO
		f.turn = 0.0
		f.yaw = yaw + toe_out(k)
		f.ball = figure * stance(k)
		f.ball.y = _height(f.ball, figure.origin.y)
		_find_room(k, f.ball, f.yaw, figure, k == 1)
		f.ball += f.aside
		f.yaw += f.askew
		f.ball.y = _rest(k, f.ball, f.yaw, figure.origin.y)
		f.ground = f.ball.y
		f.on = f.ball.y
		f.fit = 0.0

## The stride at a speed, before feet are placed. Returns where the pelvis is.
func pose(speed: float, delta: float, out: Array[Quaternion]) -> Vector3:
	_stand_time += delta
	var first: int = 0
	for i: int in LADDER.size() - 1:
		if speed > float(_bank.clips[LADDER[i]]["speed"]):
			first = i
	var lo: Dictionary = _bank.clips[LADDER[first]]
	var hi: Dictionary = _bank.clips[LADDER[first + 1]]
	var t: float = clampf((speed - float(lo["speed"])) / (float(hi["speed"]) - float(lo["speed"])), 0.0, 1.0)
	# Walking turns into running all at once, not by degrees.
	if first == 2:
		t = smoothstep(0.25, 0.60, t)
	stride = lerpf(lo["stride"], hi["stride"], t)
	var top: float = _bank.clips[LADDER[-1]]["speed"]
	var slow: float = _bank.clips[LADDER[0]]["speed"]
	if speed > top:
		stride *= pow(speed / top, 0.55)
	elif speed < slow:
		stride *= lerpf(0.42, 1.0, speed / slow)
	var natural: float = lerpf(lo["stride"], hi["stride"], t)
	stride *= 1.0 - minf(absf(_grade) * SHORTER, 0.30) * (1.0 - smoothstep(2.0, 3.2, speed))
	if stair > 0.01:
		stride = lerpf(stride, tread * (2.0 if speed < 1.45 else 4.0), stair)
	_reach = stride / natural
	for i: int in 4:
		contact[i] = lerpf(lo["contact"][i], hi["contact"][i], t)
	var want: float = smoothstep(0.06, 0.55, speed)
	moving = move_toward(lerpf(moving, want, 1.0 - exp(-11.0 * delta)), want, delta * 0.5)
	var going: bool = speed > (0.10 if _was_moving else 0.22)
	if going and not _was_moving:
		_start(speed)
	_was_moving = going
	if going:
		phase = fposmod(phase + speed * delta / stride, 1.0)
	var root: Vector3 = _bank.sample(stand_clip, _stand_time * MotionBank.FPS, out)
	root.x = root.x * 0.35 + weight * 0.044
	if moving > 0.002:
		var ra: Vector3 = _stride_at(LADDER[first], phase * 40.0, _a)
		if t > 0.002:
			var rb: Vector3 = _stride_at(LADDER[first + 1], phase * 40.0, _b)
			ra = ra.lerp(rb, t)
			for i: int in _a.size():
				_a[i] = MotionBank.blend(_a[i], _b[i], t)
		for i: int in out.size():
			out[i] = MotionBank.blend(out[i], _a[i], moving)
		root = root.lerp(ra, moving)
	return root

var _forward: Vector3 = Vector3.FORWARD

## The foot that is further behind goes first.
func _start(_speed: float) -> void:
	var gap: float = (feet[0].ball - feet[1].ball).dot(_forward)
	var k: int = 0 if gap < 0.0 else 1
	if feet[0].step >= 0.0:
		k = 0
	elif feet[1].step >= 0.0:
		k = 1
	# From standing, the other foot is under her rather than out in front, so the first step is a short one.
	phase = fposmod(contact[k * 2] + contact[k * 2 + 1] + (1.0 - contact[k * 2 + 1]) * 0.42, 1.0)
	for f: Foot in feet:
		# Setting off in the middle of a step, it goes on from where it is, not from where it last stood.
		if f.step >= 0.0:
			f.ball = f.now
			f.yaw = f.now_yaw
		f.step = -1.0

## Puts her feet on the ground and sits her hips where both can reach it. Call after the trunk is posed.
## figure: figure space to world. grip: 0 leaves the legs as posed.
func place_feet(figure: Transform3D, velocity: Vector3, delta: float, grip: float = 1.0) -> void:
	var yaw: float = figure.basis.get_euler().y
	var speed: float = Vector2(velocity.x, velocity.z).length()
	_forward = velocity / speed if speed > 0.05 else figure.basis.z
	_feel_grade(figure.origin, speed, delta)
	var inverse: Transform3D = figure.affine_inverse()
	var toe: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
	_pause -= delta
	for k: int in 2:
		var f: Foot = feet[k]
		var side: StringName = &"foot_l" if k == 0 else &"foot_r"
		var ball: Vector3 = _body.ball_of(k)
		var turned: Quaternion = _body.way(side)
		var since: float = fposmod(phase - contact[k * 2], 1.0)
		var on: bool = since < contact[k * 2 + 1]
		var up: float = maxf(ball.y - _body.ball_height, 0.0)
		var target: Vector3
		var face: float = yaw
		if _was_moving:
			f.step = -1.0
			var raw: Vector3 = figure * Vector3(ball.x, 0.0, ball.z * _reach)
			if _reach < 0.99:
				up *= lerpf(0.45, 1.0, _reach)
				turned = Quaternion.IDENTITY.slerp(turned, lerpf(0.4, 1.0, _reach))
			if on:
				if not f.planted:
					f.planted = true
					f.moves = 0
					f.ball = _this_side(raw + _forward * f.nudge, figure)
					f.yaw = yaw
					f.ground = _height(f.ball, figure.origin.y)
					f.aside = _aside(k, Vector3(f.ball.x, f.ground, f.ball.z), yaw, figure)
					f.ball += f.aside
					# It lands where it had to go, and does not slide back into what it went round.
					# Nor is it put through a wall to get clear of it.
					f.ball = _this_side(f.ball + f.pushed, figure)
					f.pushed = Vector3.ZERO
					f.aside = f.ball - raw - _forward * f.nudge
					f.on = _rest(k, f.ball, yaw, figure.origin.y)
					f.ground = f.on
					f.ball.y = f.ground
					if on_step.is_valid():
						on_step.call(k, f.ball)
					f.again = -1.0
				# In a sharp turn she comes round on the ball of the foot. Once it is too far from where it should be, she
				# picks it up and puts it down again: dragged along the floor it would look like a puppet's.
				# Moved off the edge of a stair on purpose, it is where it should be.
				var fit: Vector3 = raw + _forward * f.nudge + f.aside
				var off: Vector3 = Vector3(fit.x - f.ball.x, 0.0, fit.z - f.ball.z)
				var twist: float = wrapf(yaw - f.yaw, -PI, PI)
				var caught: bool = f.snag.length_squared() > SNAG * SNAG and f.moves < 2
				if f.again < 0.0 and (off.length() > FAR_OFF or caught) and since < contact[k * 2 + 1] * 0.8:
					f.again = 0.0
					f.from = f.ball
					f.from_yaw = f.yaw
					f.nudge = _footing(raw, _forward, figure.origin.y)[1]
					fit = raw + _forward * f.nudge
					f.aside = _aside(k, Vector3(fit.x, f.ground, fit.z), yaw, figure)
					if caught:
						f.moves += 1
						f.aside += f.snag * 1.15
					f.aside += _this_side(fit + f.aside, figure) - fit - f.aside
					fit += f.aside
					f.on = _rest(k, fit, yaw, figure.origin.y)
				if f.again >= 0.0:
					f.again += delta / AGAIN_TIME
					var s: float = smoothstep(0.0, 1.0, minf(f.again, 1.0))
					f.ball = f.from.lerp(fit, s)
					f.yaw = f.from_yaw + wrapf(yaw - f.from_yaw, -PI, PI) * s
					up = maxf(up, sin(PI * minf(f.again, 1.0)) * (0.02 + 0.10 * f.from.distance_to(Vector3(fit.x, f.from.y, fit.z))))
					if f.again >= 1.0:
						f.again = -1.0
						f.on = _rest(k, f.ball, f.yaw, figure.origin.y)
						f.ball.y = f.on
						if on_step.is_valid():
							on_step.call(k, f.ball)
				elif absf(twist) > 0.55:
					f.yaw += (twist - signf(twist) * 0.55) * minf(delta * 14.0, 1.0)
				target = f.ball
				f.ground = lerpf(f.ground, f.on, minf(delta * 10.0, 1.0))
				f.lift = f.ground
				face = f.yaw
			else:
				if f.planted:
					f.planted = false
					f.slip = Vector3(f.ball.x - raw.x, 0.0, f.ball.z - raw.z)
					f.turn = wrapf(f.yaw - yaw, -PI, PI)
					f.nudge = 0.0
					f.begun = -1.0
				var swing: float = (since - contact[k * 2 + 1]) / maxf(1.0 - contact[k * 2 + 1], 0.05)
				if f.begun < 0.0:
					f.begun = minf(swing, 0.6) if swing > 0.12 else 0.0
				var left: float = (1.0 - swing) * (1.0 - contact[k * 2 + 1]) * stride / maxf(speed, 0.3)
				if f.begun > 0.0:
					swing = clampf((swing - f.begun) / (1.0 - f.begun), 0.0, 1.0)
					up *= smoothstep(0.0, 0.4, swing)
					turned = Quaternion.IDENTITY.slerp(turned, smoothstep(0.0, 0.4, swing))
				# Look at where it will land, and move that off the edge of a stair.
				var land: Vector3 = figure.origin + velocity * left + figure.basis * Vector3(0.09 if k == 0 else -0.09, 0.0, 0.0) + _forward * stride * contact[k * 2 + 1] * 0.52
				land = _this_side(land, figure)
				var spot: Array = _footing(land, _forward, figure.origin.y)
				f.aim = lerpf(f.aim, spot[0], 1.0 - exp(-14.0 * delta)) if swing > 0.05 else spot[0]
				f.nudge = lerpf(f.nudge, spot[1], 1.0 - exp(-10.0 * delta))
				var fade: float = 1.0 - smoothstep(0.0, 0.85, swing)
				target = raw + f.slip * fade + _forward * f.nudge * smoothstep(0.25, 0.95, swing)
				var near: Vector3 = _this_side(target, figure)
				f.aside = f.aside.lerp(near - target + _aside(k, Vector3(near.x, f.ground, near.z), yaw, figure), 1.0 - exp(-22.0 * delta))
				target = _this_side(target + f.aside, figure)
				var level: float = lerpf(f.lift, f.aim, smoothstep(0.02, 0.62, swing))
				# Clear a riser before reaching it.
				var climb: float = maxf(f.aim - f.lift, 0.0)
				level += climb * 0.35 * sin(PI * clampf(swing * 1.15, 0.0, 1.0))
				var here: float = _height(target + _forward * 0.05, level)
				f.ground = maxf(level, minf(here, level + 0.10) - up)
				face = yaw + f.turn * fade
			target.y = f.ground
			f.stood = Vector3.INF
			if on:
				f.slip = Vector3.ZERO
		else:
			# Standing: feet stay where they are until standing like that would look wrong.
			var ideal: Vector3 = figure * stance(k)
			var ideal_yaw: float = yaw + toe_out(k)
			# Looked for once for each place, and kept: asked again from where that brought it, the answer might be another.
			if ideal.distance_squared_to(f.stood) > 0.0004 or absf(wrapf(ideal_yaw - f.stood_yaw, -PI, PI)) > 0.12:
				_find_room(k, Vector3(ideal.x, _height(ideal, figure.origin.y), ideal.z), ideal_yaw, figure, true)
			# Still caught on something there: a little further from it.
			var caught: bool = f.planted and f.step < 0.0 and f.snag.length_squared() > SNAG * SNAG and f.moves < 4
			if caught and feet[1 - k].step < 0.0 and _pause <= 0.0:
				f.moves += 1
				# Too far, and it is caught on the other side: back by half of that.
				f.went = f.snag * (1.15 if f.moves == 1 or f.snag.dot(f.went) >= 0.0 else 0.5)
				# Her hips have settled since she chose this place: if there is a better one now, there.
				var there: Array = _room(k, Vector3(ideal.x, _height(ideal, figure.origin.y), ideal.z), ideal_yaw, figure, true)
				if float(there[2]) < 0.2 and (there[0] as Vector3).distance_to(f.aside) > 0.01:
					f.went = (there[0] as Vector3) - f.aside
					f.askew = there[1]
				f.aside = (f.aside + f.went).limit_length(0.32)
				f.step = 0.0
				f.from = f.ball
				f.from_yaw = f.yaw
			ideal += f.aside
			ideal_yaw += f.askew
			if not f.planted:
				# Caught in mid-stride: put it down where she is stopping.
				f.planted = true
				f.step = 0.35
				f.from = figure * Vector3(ball.x, 0.0, ball.z) + f.slip * 0.3
				f.from.y = f.ground + up
				f.from_yaw = yaw
				f.now = f.from
				f.now_yaw = yaw
			var other: Foot = feet[1 - k]
			var off: Vector3 = Vector3(ideal.x - f.ball.x, 0.0, ideal.z - f.ball.z)
			var twist: float = wrapf(ideal_yaw - f.yaw, -PI, PI)
			# Left far behind by a sudden stop, a foot does not wait its turn.
			var free: bool = (other.step < 0.0 and _pause <= 0.0) or (other.step > 0.45 and off.length() > 0.30)
			# Where something is in the way she doesn't put up with nearly right.
			var fussy: bool = restless or f.askew != 0.0 or f.aside.length_squared() > 0.0001
			if f.step < 0.0 and free and (off.length() > (0.035 if fussy else 0.13) or absf(twist) > (0.16 if fussy else 0.50)):
				var worse: bool = off.length() + absf(twist) * 0.25 >= Vector3(figure * stance(1 - k) + other.aside - other.ball).length() * 0.98 + absf(wrapf(yaw + toe_out(1 - k) + other.askew - other.yaw, -PI, PI)) * 0.25 - 0.02
				if worse:
					f.step = 0.0
					f.from = f.ball
					f.from_yaw = f.yaw
			if f.step >= 0.0:
				f.step += delta / lerpf(STEP_TIME, 0.28, smoothstep(0.25, 0.60, Vector2(ideal.x - f.from.x, ideal.z - f.from.z).length()))
				var s: float = smoothstep(0.0, 1.0, clampf(f.step, 0.0, 1.0))
				var goal: Vector3 = ideal
				goal.y = _rest(k, ideal, ideal_yaw, figure.origin.y)
				target = f.from.lerp(goal, s)
				# On to a higher stair it goes up and then across, down to a lower one across and then down.
				var level: float = smoothstep(0.0, 0.55, f.step) if goal.y > f.from.y else smoothstep(0.45, 1.0, f.step)
				target.y = lerpf(f.from.y, goal.y, lerpf(s, level, smoothstep(0.03, 0.10, absf(goal.y - f.from.y))))
				var reach: float = Vector2(goal.x - f.from.x, goal.z - f.from.z).length()
				up = sin(PI * clampf(f.step, 0.0, 1.0)) * (0.035 + 0.10 * reach + maxf(goal.y - f.from.y, 0.0) * 0.5)
				turned = Quaternion(Vector3.RIGHT, 0.45 * sin(PI * clampf(f.step, 0.0, 1.0)) * (1.0 - f.step))
				face = f.from_yaw + wrapf(ideal_yaw - f.from_yaw, -PI, PI) * s
				f.ground = target.y
				f.now = target
				f.now_yaw = face
				if f.step >= 1.0:
					f.step = -1.0
					f.ball = goal
					f.yaw = ideal_yaw
					f.ground = goal.y
					f.on = goal.y
					_pause = 0.06
					up = 0.0
					if on_step.is_valid():
						on_step.call(k, f.ball)
			else:
				f.ground = lerpf(f.ground, f.on, minf(delta * 10.0, 1.0))
				f.ball.y = f.ground
				target = f.ball
				face = f.yaw
				up = 0.0
				turned = Quaternion.IDENTITY
				f.lift = f.ground
		# Turn it to face its way, and lay it to the slope when it is down.
		var slope: Quaternion = Quaternion.IDENTITY
		if f.planted and f.step < 0.0:
			slope = soles.lie(k, target, face) if soles != null else _slope(target)
		f.tilt = f.tilt.slerp(slope, 1.0 - exp(-16.0 * delta))
		var level_turn: Quaternion = Quaternion(Vector3.UP, wrapf(face - yaw, -PI, PI))
		# A foot caught mid-roll settles flat instead of snapping.
		f.held = f.held.slerp(turned, 1.0 - exp(-(90.0 if _was_moving else 16.0) * delta))
		f.up = lerpf(f.up, up, 1.0 - exp(-(90.0 if _was_moving else 24.0) * delta))
		turned = level_turn * f.held
		var local_tilt: Quaternion = Quaternion(inverse.basis) * f.tilt * Quaternion(figure.basis)
		turned = local_tilt * turned
		var place: Vector3 = inverse * target
		place.y += _body.ball_height + f.up
		if f.planted and _was_moving:
			turned = _raise_heel(k, place, turned, level_turn, grip)
		ankles[k] = place - turned * _sole[k]
		turns[k] = turned
		# The heel comes up before the toes do.
		var pitch: float = (turned * Vector3.BACK).y
		toe[k] = clampf(-asin(clampf(pitch, -1.0, 1.0)), 0.0, 0.9) if f.planted else 0.0
		if soles != null:
			_meet_ground(k, figure, toe[k] * grip, delta)
	_stand_up(delta, grip)
	# Hips no higher than both legs can reach.
	var drop: float = 0.0
	for k: int in 2:
		var hip: Vector3 = _body.at(&"thigh_l" if k == 0 else &"thigh_r")
		var flat: float = Vector2(hip.x - ankles[k].x, hip.z - ankles[k].z).length()
		var most: float = _body.leg_length * (lerpf(0.9982, 0.992, moving) if feet[k].planted else 0.997)
		var rise: float = sqrt(maxf(most * most - flat * flat, 0.04))
		drop = maxf(drop, hip.y - (ankles[k].y + rise))
	drop = clampf(drop, 0.0, 0.55)
	var low: float = STAY_LOW + absf(_grade) * 0.5
	var back: float = lerpf(9.0, 1.2, moving * (1.0 - smoothstep(low * 0.8, low * 1.6, _hip_drop)))
	_hip_drop = lerpf(_hip_drop, drop, 1.0 - exp(-(28.0 if drop > _hip_drop else back) * delta))
	_body.shift(Vector3.DOWN * maxf(_hip_drop, drop * 0.7) * grip)
	for k: int in 2:
		_body.reach_foot(k, ankles[k], turns[k], grip)
		_body.toes(k, toe[k] * grip)

## Raises or lowers a foot until its sole is on the ground: on the heel as it comes down, then flat, then on the toes.
func _meet_ground(k: int, figure: Transform3D, toe: float, delta: float) -> void:
	var f: Foot = feet[k]
	var points: PackedVector3Array = soles.points(k, ankles[k], turns[k], toe)
	var tip: Vector3 = figure * points[7]
	var over: float = 0.0
	if not f.planted and f.toe.is_finite():
		var goes: Vector3 = (tip - f.toe) * Vector3(1.0, 0.0, 1.0) / delta
		if goes.length() > 0.4:
			# A stair or a kerb ahead of her toe: over it by the time it gets there, and not up its face.
			for soon: float in [0.03, 0.07, 0.11]:
				var there: float = soles.under(tip + goes.limit_length(3.5) * soon, 0.30, 0.0)
				if is_finite(there):
					over = maxf(over, (there + 0.02 - tip.y) * (1.0 - soon * 3.5))
	f.toe = tip
	f.over = lerpf(f.over, minf(over, 0.20), 1.0 - exp(-(30.0 if over > f.over else 9.0) * delta))
	if f.over > 0.0005:
		ankles[k].y += f.over
		for i: int in points.size():
			points[i].y += f.over
	var off: float = soles.off_ground(figure, points)
	var want: float = 0.0
	if is_finite(off):
		want = clampf(off, -0.05, 0.12) if f.planted and f.step < 0.0 and f.again < 0.0 else clampf(off, 0.0, 0.12)
	# Up at once, or it would be in the ground; down to it only as fast as a foot is set down.
	f.fit = want if want > f.fit else lerpf(f.fit, want, 1.0 - exp(-26.0 * delta))
	ankles[k].y += f.fit

## Works out where a foot that belongs here can really stand. heed: her other foot stands already, so not on top of it.
func _find_room(k: int, ideal: Vector3, yaw: float, figure: Transform3D, heed: bool) -> void:
	var f: Foot = feet[k]
	f.stood = Vector3(ideal.x, figure.origin.y, ideal.z)
	f.stood_yaw = yaw
	f.moves = 0
	f.aside = Vector3.ZERO
	f.askew = 0.0
	if soles != null:
		var there: Array = _room(k, ideal, yaw, figure, heed)
		f.aside = there[0]
		f.askew = there[1]

func _room(k: int, ideal: Vector3, yaw: float, figure: Transform3D, heed: bool) -> Array:
	if soles == null:
		return [Vector3.ZERO, 0.0, 9.0]
	var other: Foot = feet[1 - k]
	var beside: Vector3 = other.stood + other.aside
	beside.y = _height(beside, figure.origin.y) if heed else 0.0
	return soles.stand(k, ideal, yaw, figure.origin, beside if heed else Vector3.INF, other.stood_yaw + other.askew,
		figure * _body.at(&"thigh_l" if k == 0 else &"thigh_r"), figure.basis * Vector3(0.10 if k == 0 else -0.10, 0.0, 1.0))

func _aside(k: int, ball: Vector3, yaw: float, figure: Transform3D) -> Vector3:
	return soles.aside(k, ball, yaw, figure.origin, true) if soles != null else Vector3.ZERO

func _this_side(at: Vector3, figure: Transform3D) -> Vector3:
	return soles.this_side(figure.origin, at) if soles != null else at

## The foot behind her rolls up on its ball as she leaves it, as far as it must for that leg to reach.
func _raise_heel(k: int, ball: Vector3, turned: Quaternion, level_turn: Quaternion, grip: float) -> Quaternion:
	var hip: Vector3 = _body.at(&"thigh_l" if k == 0 else &"thigh_r") + Vector3.DOWN * _hip_drop * 0.5 * grip
	if ball.z > hip.z - 0.02:
		return turned
	var most: float = _body.leg_length * 0.985
	var by: float = 0.0
	var way: Quaternion = turned
	while hip.distance_to(ball - way * _sole[k]) > most and by < HEEL_UP:
		by += 0.02
		way = Quaternion(level_turn * Vector3.RIGHT, by) * turned
	return way

## Kerbs and stairs are not slopes: only an even rise from well behind her to well ahead counts.
func _feel_grade(at: Vector3, speed: float, delta: float) -> void:
	var now: float = 0.0
	if speed > 0.2 and stair < 0.5:
		var here: float = _height(at, at.y)
		var up: float = (_height(at + _forward * 0.45, here) - here) / 0.45
		var down: float = (here - _height(at - _forward * 0.45, here)) / 0.45
		if up * down > 0.0 and maxf(absf(up), absf(down)) < 0.45:
			now = signf(up) * minf(absf(up), absf(down))
	_grade = lerpf(_grade, now, 1.0 - exp(-4.0 * delta))

## Raises or lowers her hips until the leg that carries her is all but straight, as anyone's is who is at ease.
func _stand_up(delta: float, grip: float) -> void:
	var up: float = INF
	for k: int in 2:
		if not feet[k].planted:
			continue
		var hip: Vector3 = _body.at(&"thigh_l" if k == 0 else &"thigh_r")
		var flat: float = Vector2(hip.x - ankles[k].x, hip.z - ankles[k].z).length()
		var most: float = _body.leg_length * cos(EASY_KNEE * 0.5)
		up = minf(up, ankles[k].y + sqrt(maxf(most * most - flat * flat, 0.04)) - hip.y)
	if not is_finite(up):
		up = 0.0
	# Walking, the captured stride already has it right to a centimetre or two.
	up = clampf(up, lerpf(-0.08, 0.0, moving), lerpf(0.08, 0.018, moving)) * tall * (1.0 - stair)
	_rise = lerpf(_rise, up, 1.0 - exp(-lerpf(9.0, 14.0, moving) * delta))
	_body.shift(Vector3.UP * _rise * grip)

func hip_drop() -> float:
	return _hip_drop

func _height(at: Vector3, near: float) -> float:
	var hit: Dictionary = _ground.call(Vector3(at.x, near, at.z))
	return hit["y"] if not hit.is_empty() else near

## The same for a whole boot, and not only the ball of it.
func _rest(k: int, at: Vector3, yaw: float, near: float) -> float:
	var y: float = _height(at, near)
	return soles.carries(k, Vector3(at.x, y, at.z), yaw) if soles != null else y

func _slope(at: Vector3) -> Quaternion:
	var hit: Dictionary = _ground.call(at)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.75:
		return Quaternion.IDENTITY
	return Quaternion(Vector3.UP, hit["normal"])

## The best place near a landing spot: [height, how far to move it along the way she is going].
func _footing(land: Vector3, along: Vector3, near: float) -> Array:
	var here: float = _height(land, near)
	var heel: float = _height(land - along * 0.17, near)
	var tip: float = _height(land + along * 0.06, near)
	if absf(here - heel) < 0.07 and absf(here - tip) < 0.07:
		return [here, 0.0]
	for by: float in [0.07, -0.07, 0.13, -0.13, 0.18]:
		var h: float = _height(land + along * by, near)
		if absf(h - _height(land + along * (by - 0.16), near)) < 0.05 and absf(h - _height(land + along * (by + 0.05), near)) < 0.05:
			return [h, by]
	return [maxf(here, heel), 0.0]
