class_name PersonThings
extends RefCounted
## Picking a thing up from where she sits, holding it, using it and putting it back.
##
## The thing leads. It moves on one unbroken path, from the table to where she holds it, to her lips, and back to the
## very spot it came from; her hand is worked out from it each frame, then her arm from her hand, then how far she has to
## lean from her arm. Nothing is ever handed over between the table and her, so there is no moment at which it could jump.

enum Do { NOTHING, REACH, LIFT, OPEN, HOLD, SHUT, PLACE, LEAVE }

## No quicker than this, and longer when it has far to go or far to turn.
const LIFT_TIME: float = 1.05
const PLACE_TIME: float = 1.15
const LEAVE_TIME: float = 0.80
const OPEN_TIME: float = 1.45
const SHUT_TIME: float = 1.10
const TURN_TIME: float = 2.3
## A sip: up, tip, drink, level, down.
const SIP: Array[float] = [0.95, 0.40, 0.85, 0.35, 1.05]
## Her lips, from her head joint, on the resting figure.
const LIPS: Vector3 = Vector3(0.0, 1.5290, 0.1500)
## How far round to the head of a book her fingers point as they come in from its edge.
const SKEW: float = 0.61
const LINES: int = 24
const LINE_TIME: float = 1.25

var her: Person
var body: PersonBody
var thing: Thing
var doing: Do = Do.NOTHING
## The hand that carries it.
var k: int = 1
## Wanted back on the table as soon as she can.
var back: bool = false
var sip_at: float = -1.0
## Where it is, in the space she sits in.
var now: Transform3D = Transform3D.IDENTITY

var _t: float = 0.0
var _reach_time: float = 0.8
var _carry_time: float = 1.0
var _from: Transform3D
var _from_hand: Transform3D
## How her hand lies on it: a turn from its space to the hand's.
var _held_as: Quaternion = Quaternion.IDENTITY
var _join: float = 0.0
var _next_sip: float = 3.0
var _turn_at: float = -1.0
var _reading: float = 0.0
var _lips: Vector3 = Vector3.ZERO
var _lean: float = 0.0
var _drunk: float = 0.0
var _hand_now: Transform3D
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init(person: Person) -> void:
	her = person
	body = person.body
	_rng.randomize()

func has_hold() -> bool:
	return doing >= Do.LIFT and doing <= Do.PLACE

## On the way to or from it, when it is no use asking for anything else.
func moving() -> bool:
	return doing != Do.NOTHING and doing != Do.HOLD

func is_sipping() -> bool:
	return sip_at >= 0.0

## How far her lips are round the rim, 0 to 1.
func at_lips() -> float:
	return smoothstep(SIP[0] - 0.1, SIP[0] + 0.1, sip_at) * (1.0 - smoothstep(SIP[0] + SIP[1] + SIP[2] + 0.1, SIP[0] + SIP[1] + SIP[2] + SIP[3], sip_at)) if sip_at >= 0.0 else 0.0

func pick_up(what: Thing) -> void:
	if doing != Do.NOTHING:
		return
	thing = what
	k = what.hand
	back = false
	_join = 0.0
	sip_at = -1.0
	_turn_at = -1.0
	_reading = 0.0
	_next_sip = _rng.randf_range(1.6, 3.0)
	now = _rest()
	_held_as = now.basis.get_rotation_quaternion().inverse() * _first_turn()
	_from_hand = _wrist_as_posed(k)
	var far: float = _from_hand.origin.distance_to(_wrist(now, _hold(), k).origin)
	_reach_time = clampf(0.50 + 0.65 * far, 0.65, 1.15)
	_go(Do.REACH)

## Puts it down where it came from. What she is in the middle of comes to an end first.
func put_down() -> void:
	back = true
	if doing == Do.REACH:
		_from_hand = _hand_now
		thing = null
		_go(Do.LEAVE)

## Only for when she is taken somewhere else at once.
func drop() -> void:
	if thing != null and has_hold():
		thing.put_back()
	thing = null
	doing = Do.NOTHING
	sip_at = -1.0

func _go(next: Do) -> void:
	doing = next
	_t = 0.0
	_from = now
	if next == Do.LIFT or next == Do.PLACE:
		var to: Transform3D = _held() if next == Do.LIFT else _rest()
		var turned: float = _from.basis.get_rotation_quaternion().angle_to(to.basis.get_rotation_quaternion())
		_carry_time = maxf(LIFT_TIME if next == Do.LIFT else PLACE_TIME, maxf((_from.origin.distance_to(to.origin) + thing.over) * 1.55, turned * 0.55))

# --- Each frame she sits ----------------------------------------------------------------------

func update(delta: float) -> void:
	if doing == Do.NOTHING:
		return
	_t += delta
	var was: Array[Transform3D] = [_wrist_as_posed(0), _wrist_as_posed(1)]
	var wants: Array[Transform3D] = [was[0], was[1]]
	var o: int = 1 - k
	match doing:
		Do.REACH:
			var s: float = _ease(_t / _reach_time)
			wants[k] = _reach(was[k], _wrist(now, _hold(), k), s, delta)
			_close(k, _hold(), smoothstep(0.80, 1.0, s), 0.9)
			if _t >= _reach_time + 0.05:
				_go(Do.LIFT)
		Do.LIFT:
			var s: float = _ease(_t / _carry_time)
			now = _between(_from, _held(), s, 0.13 + thing.over * 1.6, 0.05 + thing.over * 0.5)
			if _t >= _carry_time:
				_go(Do.HOLD if thing.is_cup() else Do.OPEN)
		Do.OPEN:
			now = _held()
			_join = _ease(_t / 0.55)
			thing.set_open(_ease((_t - 0.45) / (OPEN_TIME - 0.45)))
			if _t >= OPEN_TIME:
				_go(Do.SHUT if back else Do.HOLD)
		Do.HOLD:
			_use(delta)
		Do.SHUT:
			now = _held()
			thing.set_open(1.0 - _ease(_t / (SHUT_TIME - 0.15)))
			if _t >= SHUT_TIME:
				_go(Do.PLACE)
		Do.PLACE:
			var s: float = _ease(_t / _carry_time)
			now = _between(_from, _rest(), s, 0.05 + thing.over * 0.5, 0.13 + thing.over * 1.6)
			_join = move_toward(_join, 0.0, delta / 0.45)
			if _t >= _carry_time:
				now = _rest()
				thing.put_back()
				if Things.current != null:
					Things.current.sound(thing.home.origin, &"set_book" if not thing.is_cup() else &"set_cup")
				_from_hand = _wrist(now, _hold(), k)
				_go(Do.LEAVE)
		Do.LEAVE:
			var s: float = _ease(_t / LEAVE_TIME)
			wants[k] = _leave(_from_hand, was[k], s)
			if thing != null:
				_close(k, _hold(), 1.0 - smoothstep(0.0, 0.22, s), 0.9)
			if _t >= LEAVE_TIME:
				doing = Do.NOTHING
				thing = null
	if has_hold():
		wants[k] = _wrist(now, _hold(), k)
		_close(k, _hold(), 1.0, 1.0)
		if _join > 0.0:
			_second_hand(o, was, wants)
		if _turn_at >= 0.0:
			_turning_hand(wants)
		thing.move_to(her.frame() * now)
	_hand_now = wants[k]
	_place_arms(was, wants, delta)

## What she does with it once she has it.
func _use(delta: float) -> void:
	if thing.is_cup():
		_join = move_toward(_join, 1.0 if thing.kind == &"mug" and not back else 0.0, delta / 0.75)
		if sip_at < 0.0:
			_next_sip -= delta
			if back:
				_go(Do.PLACE)
				return
			if _next_sip <= 0.0:
				sip_at = 0.0
				_drunk = 0.0
		if sip_at >= 0.0:
			# Asked to put it down on the way up, she does not drink first.
			if back and sip_at < SIP[0] * 0.8:
				sip_at = -1.0
				thing.tip(0.0)
				_go(Do.PLACE)
				return
			sip_at += delta
			var drink: float = clampf((sip_at - SIP[0] - SIP[1] * 0.7) / SIP[2], 0.0, 1.0)
			thing.drink((drink - _drunk) * 0.11)
			_drunk = drink
			if sip_at >= SIP[0] + SIP[1] + SIP[2] + SIP[3] + SIP[4]:
				sip_at = -1.0
				_next_sip = _rng.randf_range(7.0, 17.0)
		now = _held()
		return
	now = _held()
	_join = 1.0
	if _turn_at >= 0.0:
		_turn_at += delta
		var far: float = clampf((_turn_at - 0.55) / 1.15, 0.0, 1.0)
		if far > 0.0 and (thing.turning >= 0.0 or far < 1.0):
			thing.turn_page(far)
		if _turn_at >= TURN_TIME:
			_turn_at = -1.0
			_reading = 0.0
	elif back:
		_go(Do.SHUT)
	else:
		_reading += delta
		if _reading > LINES * 2 * LINE_TIME and thing.can_turn():
			turn()

func turn() -> void:
	if _turn_at < 0.0 and doing == Do.HOLD and not thing.is_cup() and thing.can_turn():
		_turn_at = 0.0
		if Things.current != null:
			Things.current.sound(thing.global_position, &"page")

# --- Where the thing is -----------------------------------------------------------------------

func _rest() -> Transform3D:
	return her.frame().affine_inverse() * thing.home

## Where it is while she has it. This follows her as she breathes and sways.
func _held() -> Transform3D:
	var side: float = 1.0 if k == 0 else -1.0
	var hips: Vector3 = body.at(&"pelvis")
	# It goes along with her chest, though not all the way.
	var chest: Vector3 = body.at(&"spine3") - hips
	var sway: Vector3 = (chest - Vector3(0.0, chest.y, 0.0)) * 0.35
	if not thing.is_cup():
		var lap: Transform3D = Transform3D(Basis(Vector3.RIGHT, -0.62), hips + Vector3(0.0, 0.250, 0.360) + sway)
		return lap
	var grip: float = thing.facts["grip"]
	var at: Vector3
	var turned: Quaternion
	match thing.kind:
		&"mug":
			at = Vector3(side * 0.030, 0.275, 0.270)
			turned = _upright(k, 0.55)
		&"wine":
			at = Vector3(side * 0.150, 0.320, 0.300)
			turned = _upright(k, 0.50)
		_:
			at = Vector3(side * 0.110, 0.260, 0.300)
			turned = _upright(k, 0.50)
	at += hips + sway
	# Over the table, if that is where her lap is.
	var top: Vector3 = _rest().origin
	if top.z > hips.z + 0.18 and absf(top.x - hips.x) < 0.5:
		at.y = maxf(at.y, top.y + grip + 0.065)
	var level: Quaternion = turned * _held_as.inverse()
	var held: Transform3D = Transform3D(Basis(level), at - Vector3.UP * grip)
	if sip_at < 0.0:
		return held
	var up: float = _ease(sip_at / SIP[0]) * (1.0 - _ease((sip_at - SIP[0] - SIP[1] - SIP[2] - SIP[3]) / SIP[4]))
	var tip: float = _ease((sip_at - SIP[0] * 0.80) / (SIP[1] + SIP[0] * 0.2)) * (1.0 - _ease((sip_at - SIP[0] - SIP[1] - SIP[2]) / (SIP[3] + SIP[4] * 0.15)))
	thing.tip(tip)
	var tilt: Quaternion = Quaternion(Vector3.RIGHT, -thing.tips_by() * tip)
	# The cup comes round in front of her face, so that her forearm can rise to it from her side.
	var near: Quaternion = tilt * _upright(k, 0.75 if thing.kind == &"mug" else 1.15) * _held_as.inverse()
	var rim: Vector3 = tilt * Vector3(0.0, thing.facts["rim"], -float(thing.facts["lip"]))
	var lips: Vector3 = _lips - rim + Vector3(0.0, 0.0, 0.002)
	var to: Transform3D = Transform3D(Basis(level.slerp(near, up)), held.origin.lerp(lips, up))
	# Up along a bow, away from her chest.
	to.origin.z += 0.035 * sin(PI * up)
	return to

## A hand round something upright, its fingers pointing this far across her from straight ahead.
func _upright(h: int, across: float) -> Quaternion:
	var side: float = 1.0 if h == 0 else -1.0
	return body.hand_turn(h, Vector3(-side * sin(across), 0.0, cos(across)), Vector3(-side * cos(across), 0.0, -sin(across)))

## From one place to another without stopping, leaving and arriving straight up and down. rise and fall: by how much.
func _between(a: Transform3D, b: Transform3D, s: float, rise: float, fall: float) -> Transform3D:
	var at: Vector3 = a.origin.bezier_interpolate(a.origin + Vector3.UP * rise, b.origin + Vector3.UP * fall, b.origin, s)
	# It is turned mostly near the table, where her wrist has room for it, rather than up in front of her.
	var round_: float = pow(s, 0.62) if doing == Do.LIFT else 1.0 - pow(1.0 - s, 0.62)
	var turned: Quaternion = a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), round_)
	return Transform3D(Basis(turned), at)

static func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)

# --- Her hands --------------------------------------------------------------------------------

## How the hand that comes for it lies as it takes hold.
func _first_turn() -> Quaternion:
	if thing.is_cup():
		var shoulder: Vector3 = body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
		var out: Vector3 = ((shoulder - now.origin) * Vector3(1.0, 0.0, 1.0)).normalized()
		var ways: Array[Vector3] = PersonGrip.way_to(&"cup", k, out, Vector3.UP)
		return body.hand_turn(k, ways[0], ways[1])
	return now.basis.get_rotation_quaternion() * _at_edge(1)

## A hand at the outer edge of an open half, in the book's own space.
func _at_edge(h: int) -> Quaternion:
	return body.hand_turn(h, Vector3(cos(SKEW) * (1.0 if h == 1 else -1.0), 0.0, sin(SKEW)), Vector3.UP)

func _hold() -> PersonGrip.Hold:
	if thing.is_cup():
		return her.grips.find(k, &"cup", thing.facts["size"], _held_as.inverse() * Vector3.UP)
	# Her thumb lets the front go as it opens, then comes down on the page.
	var shut: PersonGrip.Hold = her.grips.slab(1, thing.height())
	var flat: PersonGrip.Hold = her.grips.laid(1, 0.0, PackedFloat32Array())
	var page: PersonGrip.Hold = her.grips.slab(1, thing.height() * 0.5)
	var o: float = thing.open
	if o < 0.5:
		var h: PersonGrip.Hold = PersonGrip.mix(shut, flat, smoothstep(0.0, 0.10, o))
		if h != shut:
			h.middle = shut.middle
		return h
	var h: PersonGrip.Hold = PersonGrip.mix(flat, page, smoothstep(0.70, 1.0, o))
	if h != page:
		h.middle = page.middle
	return h

## The place on it that this hand holds.
func _place() -> Vector3:
	if thing.is_cup():
		return Vector3.UP * float(thing.facts["grip"])
	return Vector3(-float(thing.facts["d"]), 0.0, -0.022)

## Where the wrist is, and how the hand is turned, when it holds a thing that is there.
func _wrist(at: Transform3D, hold: PersonGrip.Hold, _h: int) -> Transform3D:
	var turned: Quaternion = (at.basis.get_rotation_quaternion() * _held_as).normalized()
	return Transform3D(Basis(turned), at * _place() - turned * hold.middle)

func _wrist_as_posed(h: int) -> Transform3D:
	return Transform3D(Basis(body.way(&"hand_l" if h == 0 else &"hand_r")), body.hand_of(h))

func _close(h: int, hold: PersonGrip.Hold, closed: float, open_: float) -> void:
	body.grip[h] = hold
	body.grip_in[h] = closed
	body.curl[h] = lerpf(body.curl[h], 0.14, open_ * (1.0 - closed))

## Out to it with an open hand: up off her lap, over the edge of the table if there is one, and in from the side.
func _reach(rest: Transform3D, there: Transform3D, s: float, _delta: float) -> Transform3D:
	var ways: Array[Vector3] = _way_in(rest, there)
	return Transform3D(Basis(rest.basis.get_rotation_quaternion().slerp(there.basis.get_rotation_quaternion(), smoothstep(0.10, 0.80, s))), rest.origin.bezier_interpolate(ways[0], ways[1], there.origin, s))

func _leave(from: Transform3D, rest: Transform3D, s: float) -> Transform3D:
	var ways: Array[Vector3] = _way_in(rest, from)
	return Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(rest.basis.get_rotation_quaternion(), smoothstep(0.20, 0.95, s))), from.origin.bezier_interpolate(ways[1], ways[0], rest.origin, s))

func _way_in(rest: Transform3D, there: Transform3D) -> Array[Vector3]:
	var q: Quaternion = there.basis.get_rotation_quaternion()
	var cup: bool = thing == null or thing.is_cup()
	var off: Vector3 = -(q * (body.palm_rest(k) if cup else body.reach_way(k))) * (0.13 if cup else 0.16)
	off.y = maxf(off.y, 0.0) + (0.05 if cup else 0.0)
	var up: Vector3 = rest.origin + Vector3.UP * 0.10
	if there.origin.z > rest.origin.z - 0.12 and there.origin.y > rest.origin.y:
		# Close in to her until it is over the edge.
		up = Vector3(rest.origin.x, there.origin.y + 0.16, minf(rest.origin.z, body.at(&"pelvis").z + 0.12))
	return [up, there.origin + off]

## The other hand comes to help: under a warm mug, or to open a book and hold its other half.
func _second_hand(o: int, was: Array[Transform3D], wants: Array[Transform3D]) -> void:
	var side: float = 1.0 if o == 0 else -1.0
	var hold: PersonGrip.Hold
	var there: Transform3D
	var close: Vector3
	if thing.is_cup():
		hold = her.grips.laid(o, 0.0, PackedFloat32Array())
		var tipped: Quaternion = Quaternion(Vector3.UP, now.basis.y.normalized())
		var turned: Quaternion = tipped * body.hand_turn(o, Vector3(-side * 0.88, 0.0, 0.48), Vector3.UP)
		there = Transform3D(Basis(turned), now.origin + now.basis.y * 0.001 - turned * (hold.middle + body.reach_way(o) * 0.012))
		close = Vector3(side * 0.05, -0.06, 0.0)
	else:
		# In the space of the half she opens. She starts with her palm on the shut cover, fingers over its edge, and
		# comes round with it until she has it from outside.
		var p: float = thing.open
		var a: float = lerpf(1.10, -0.96, smoothstep(0.0, 0.95, p))
		var half: Transform3D = now * thing.left_half()
		var d: float = thing.facts["d"]
		var spot: Vector3 = Vector3(lerpf(d * 0.62, d, smoothstep(0.25, 1.0, p)), 0.0, -0.022)
		var turned: Quaternion = half.basis.get_rotation_quaternion() * body.hand_turn(o, Vector3(sin(a), 0.0, cos(a)), Vector3.UP)
		var flat: PersonGrip.Hold = her.grips.laid(o, 0.0, PackedFloat32Array())
		var slab: PersonGrip.Hold = her.grips.slab(o, thing.height() * 0.5)
		hold = PersonGrip.mix(flat, slab, smoothstep(0.70, 1.0, p))
		there = Transform3D(Basis(turned), half * spot - turned * flat.middle.lerp(slab.middle, smoothstep(0.25, 1.0, p)))
		close = Vector3(0.02, 0.10, -0.02)
	var s: float = _join
	var rest: Transform3D = was[o]
	wants[o] = Transform3D(Basis(rest.basis.get_rotation_quaternion().slerp(there.basis.get_rotation_quaternion(), smoothstep(0.0, 0.9, s))), rest.origin.bezier_interpolate(rest.origin + Vector3(side * 0.03, 0.06, 0.02), there.origin + close, there.origin, s))
	_close(o, hold, smoothstep(0.75, 1.0, s), s)

## Her right hand goes up to the corner of the page, takes it over, and comes back to its place.
func _turning_hand(wants: Array[Transform3D]) -> void:
	var out: float = _ease(_turn_at / 0.55) * (1.0 - _ease((_turn_at - 1.30) / (TURN_TIME - 1.30)))
	var far: float = clampf((_turn_at - 0.55) / 1.15, 0.0, 1.0)
	# She lets it fall the last of the way by itself.
	var t: float = minf(far, 0.62)
	var corner: Vector3 = now * (thing.leaf_edge(t) + Vector3(0.0, 0.0, float(thing.facts["h"]) * 0.33))
	var pinch: PersonGrip.Hold = her.grips.find(1, &"pull", 0.004, Vector3.ZERO)
	var turned: Quaternion = now.basis.get_rotation_quaternion() * body.hand_turn(1, Vector3(0.55, -0.10, 0.80), Vector3(0.50, -0.86, -0.10).slerp(Vector3(0.93, 0.30, -0.20).normalized(), t))
	var there: Transform3D = Transform3D(Basis(turned), corner - turned * pinch.middle)
	var here: Transform3D = wants[1]
	var up: Vector3 = now.basis.y * 0.06 - now.basis.x * 0.05
	wants[1] = Transform3D(Basis(here.basis.get_rotation_quaternion().slerp(there.basis.get_rotation_quaternion(), out)), here.origin.bezier_interpolate(here.origin + up, there.origin + up, there.origin, out))
	_close(1, PersonGrip.mix(_hold(), pinch, smoothstep(0.25, 0.75, out)), 1.0, 0.0)

# --- The rest of her ---------------------------------------------------------------------------

## Leans as far as the hand needs, then brings both arms to where they belong. Her legs stay as they were.
func _place_arms(was: Array[Transform3D], wants: Array[Transform3D], _delta: float) -> void:
	var ankles: Array[Transform3D] = []
	var knees: Array[Vector3] = []
	for h: int in 2:
		ankles.append(Transform3D(Basis(body.way(&"foot_l" if h == 0 else &"foot_r")), body.ankle_of(h)))
		knees.append(body.knee_of(h))
	var turned: bool = false
	for again: int in 3:
		if not _lean_for(wants[k].origin):
			break
		turned = true
	if turned:
		for h: int in 2:
			var hip: Vector3 = body.at(&"thigh_l" if h == 0 else &"thigh_r")
			body.reach_foot(h, ankles[h].origin, ankles[h].basis.get_rotation_quaternion(), 1.0, (knees[h] - (hip + ankles[h].origin) * 0.5).normalized())
	for h: int in 2:
		var busy: bool = h == k or _join > 0.0
		if not busy and not turned:
			continue
		var side: float = 1.0 if h == 0 else -1.0
		var elbow: Vector3 = body.at(&"forearm_l" if h == 0 else &"forearm_r") - body.at(&"upperarm_l" if h == 0 else &"upperarm_r")
		# From wherever it was it goes where her wrist is easy.
		var apart: float = smoothstep(0.03, 0.22, was[h].origin.distance_to(wants[h].origin)) if busy else 0.0
		var hint: Vector3 = elbow.normalized().lerp(body.easy_elbow(h, wants[h].origin, wants[h].basis.get_rotation_quaternion()), apart)
		body.reach_hand(h, wants[h].origin, hint, 1.0)
		var i: int = body.id[&"hand_l" if h == 0 else &"hand_r"]
		body.rot[i] = wants[h].basis.get_rotation_quaternion()
		body._carry_hand(h)

## Bends her at the hips toward something her arm is too short for. Returns whether it had to.
func _lean_for(wrist: Vector3) -> bool:
	var hips: Vector3 = body.at(&"pelvis")
	var shoulder: Vector3 = body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
	var most: float = body.arm_length * 0.94
	if shoulder.distance_to(wrist) <= most:
		return false
	var way: Vector3 = ((wrist - shoulder) * Vector3(1.0, 0.0, 1.0)).normalized()
	if way == Vector3.ZERO:
		return false
	var axis: Vector3 = Vector3.UP.cross(way)
	var arm: Vector3 = shoulder - hips
	var a: float = 0.0
	var b: float = 0.0
	while b < 1.1 and (hips + arm.rotated(axis, b)).distance_to(wrist) > most:
		a = b
		b += 0.08
	for i: int in 9:
		var m: float = (a + b) * 0.5
		if (hips + arm.rotated(axis, m)).distance_to(wrist) > most:
			a = m
		else:
			b = m
	body.turn(&"pelvis", Quaternion(axis, b * 0.62))
	body.turn(&"spine1", Quaternion(axis, b * 0.24))
	body.turn(&"spine3", Quaternion(axis, b * 0.20))
	her.poses.nod(-0.35 * b)
	return b > 0.001

## Her lips as they ended up this frame, for the next.
func after() -> void:
	_lips = body.at(&"head") + body.way(&"head") * (LIPS - body.rest[body.id[&"head"]])

## What she looks at, in the world, or INF for whatever she likes. head: where her face turns, rather than her eyes.
func look(head: bool) -> Vector3:
	match doing:
		Do.REACH, Do.PLACE:
			return thing.home.origin + Vector3.UP * 0.04
		Do.LIFT:
			return thing.global_position + Vector3.UP * 0.05 if _t < _carry_time * 0.6 or not thing.is_cup() else Vector3.INF
		Do.OPEN, Do.SHUT:
			return thing.global_position
		Do.HOLD:
			if thing.is_cup():
				if sip_at < 0.0:
					return Vector3.INF
				if sip_at < SIP[0] * 0.7:
					return thing.global_position + Vector3.UP * 0.06
				if sip_at < SIP[0] + SIP[1] + SIP[2] + SIP[3]:
					return her.frame() * (_lips + Vector3(0.0, 0.10 + 0.20 * at_lips(), 1.6))
				return Vector3.INF
			return her.frame() * now * (_reading_at() if not head else Vector3(0.0, 0.0, 0.0))
	return Vector3.INF

## The word she is at: along the lines of one page, then the other.
func _reading_at() -> Vector3:
	var d: float = thing.facts["d"]
	var h: float = thing.facts["h"]
	if _turn_at >= 0.0:
		return Vector3(0.0, 0.0, h * 0.3)
	var line: float = _reading / LINE_TIME
	var right: bool = line >= LINES
	line = fmod(minf(line, LINES * 2 - 0.01), LINES)
	# In four or five looks, not a glide.
	var along: float = floorf(fposmod(line, 1.0) * 5.0) / 4.0
	var x: float = lerpf(d * 0.88, d * 0.14, along) - (d * 1.02 if right else 0.0)
	return Vector3(x, 0.01, h * (0.40 - 0.80 * floorf(line) / LINES))
