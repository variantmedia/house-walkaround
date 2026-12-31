class_name PlayerCamera
extends Camera3D
## The view of her: over the right shoulder, swinging about her as you look around, coming in when
## walls crowd it, and dropping back into her own eyes to look at something closely.

const RADIUS: float = 0.15
## As near as anything may come to the lens before it would be cut open by it.
const LENS: float = 0.075
## How far it may rise to pass over what it only grazes, and how fast, a second.
const OVER: float = 0.34
const RISES: float = 1.1
## The view gives a little as she moves: it trails her by this many seconds of her walk, and looks this many ahead of
## her when she crosses it. Neither ever swings past.
const TRAILS: float = 0.075
const LEADS: float = 0.10
const GIVES: float = 0.22
## It looks this many seconds ahead of her for what will come between them, so that it is already coming in by then.
const FORESEES: float = 0.7
## And this many ahead of the way you turn it.
const TURNS: float = 0.28
## Lower by this at the back as she goes upstairs, to stay under the floor above until she is nearly through it.
const UNDER: float = 0.45
## With a wall right behind her the view goes further to the side of her, a little higher, and opens up by this many degrees.
const TIGHT: Vector3 = Vector3(0.16, 0.10, 7.0)
## Her head stays within this part of the picture's half width: the view turns towards her, by no more than the second
## (radians), when it is so close beside her that she would leave it.
const KEEPS: Vector2 = Vector2(0.62, 0.60)
## Nearer than this she starts to fade; nearer than the first she is not drawn at all.
const FADE: Vector2 = Vector2(0.30, 0.58)
## How far back the view sits, by what she is doing, with the distance setting at 1.
const BACK: Dictionary[StringName, float] = {&"Walking": 2.15, &"Running": 2.55, &"Falling": 2.55, &"SurfaceSwimming": 2.7, &"Underwater": 2.8, &"SlideRiding": 3.1, &"Seated": 2.15}

## 1 seeing through her eyes, 0 watching her.
var close: float = 0.0
## Where the view turns about.
var pivot: Vector3 = Vector3.ZERO

## The close look at her by the fire.
var portrait: Portrait
## What is sharp and what is soft.
var focus: Focus

var _player: Player
var _director: GraphicsDirector
var _slip: Vector3 = Vector3.ZERO
var _was: Vector3 = Vector3.INF
var _back: float = 2.0
var _want: float = 2.0
var _side: float = 0.3
var _high: float = 1.45
## Raised by this much, to be clear of a chair back or whatever else her head is against.
var _lift: float = 0.0
var _lowers: bool = false
var _lift_speed: float = 0.0
## Slid this far to the side, to pass a corner that would otherwise catch the view.
var _dodge: float = 0.0
var _dodge_speed: float = 0.0
var _dodge_to: float = 0.0
## Raised at the back, to see over something low behind her.
var _over: float = 0.0
## Where her walking has carried the view, off its place.
var _drift: Vector3 = Vector3.ZERO
## Lowered at the back, on the way up a stair.
var _under: float = 0.0
## How fast she is getting along, up and down as well.
var _pace: Vector3 = Vector3.ZERO
## How fast the view is being turned, to the left, a second.
var _turning: float = 0.0
var _yaw_was: float = INF
## How little room there is behind her, 0 to 1.
var _tight: float = 0.0
## Turned this far towards her.
var _glance: float = 0.0
var _shape: SphereShape3D = SphereShape3D.new()
var _query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()

func _ready() -> void:
	_player = get_node(^"../..") as Player
	portrait = Portrait.new(self, _player)
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 10
	_shape.radius = RADIUS
	_query.shape = _shape
	# The house, and the curtains that only the view minds.
	_query.collision_mask = 1 | 8

## Forgets where it was, after she is put somewhere else.
func snap() -> void:
	_was = Vector3.INF
	_slip = Vector3.ZERO
	_drift = Vector3.ZERO
	_over = 0.0
	_under = 0.0
	_pace = Vector3.ZERO
	_turning = 0.0
	_yaw_was = INF
	_glance = 0.0
	_lift_speed = 0.0

func first_person() -> bool:
	return close > 0.5

func _process(delta: float) -> void:
	var person: Person = _player.person
	var eye: Transform3D = _player.head_transform()
	var looking: bool = InputRouter.close_held() or Settings.camera_distance < 0.12 or person == null
	close = move_toward(close, 1.0 if looking else 0.0, delta * 3.6)
	var c: float = smoothstep(0.0, 1.0, close)
	fov = lerpf(Settings.field_of_view * 0.90, Settings.field_of_view * (0.86 if InputRouter.close_held() and Settings.camera_distance >= 0.12 else 1.0), c)
	if person == null:
		global_transform = eye
		return
	_find_pivot(person, delta)
	var view: Basis = Basis(Vector3.UP, _player.view_yaw()) * Basis(Vector3.RIGHT, _player.pitch)
	var state: StringName = _player.state_name()
	var zoom: float = maxf(Settings.camera_distance, 0.3)
	_want = lerpf(_want, BACK.get(state, 2.2) * zoom, 1.0 - exp(-2.2 * delta))
	_side = lerpf(_side, 0.10 if state == &"SlideRiding" else 0.0 if state == &"Underwater" or state == &"SurfaceSwimming" or state == &"Seated" else 0.30 * minf(zoom, 1.2), 1.0 - exp(-3.0 * delta))
	# Looking up from low down, the view would sink into the ground: come in instead.
	# Rising as she nears a chair back, before the view would touch it, and down again gently.
	var room: float = _crowded(pivot, RADIUS + 0.09)
	# It comes down only for more than a trifle, or it would bob as she breathes.
	if room > _lift:
		_lift = lerpf(_lift, room, 1.0 - exp(-9.0 * delta))
		_lowers = false
		_lift_speed = 0.0
	else:
		# Once it does, it goes all the way, starting and stopping softly.
		_lowers = _lift > 0.0 and (room < _lift - 0.025 or room <= 0.0 or (_lowers and room < _lift - 0.002))
		_lift_speed = move_toward(_lift_speed, clampf((_lift - room) * 4.0 + 0.004, 0.0, 0.25) if _lowers else 0.0, delta * 1.2)
		_lift = maxf(_lift - _lift_speed * delta, room)
	if room > 0.0:
		_lift = maxf(_lift, _crowded(pivot, RADIUS + 0.01))
	pivot.y += _lift
	_drift = _drift.lerp(_drifting(person, view), 1.0 - exp(-3.2 * delta))
	var from: Vector3 = pivot + _drift * _clear(pivot, _drift)
	_tight = lerpf(_tight, 1.0 - smoothstep(0.55, 1.25, _back), 1.0 - exp(-3.0 * delta)) if state != &"Seated" else 0.0
	fov += TIGHT.z * _tight * (1.0 - c)
	var shoulder: Vector3 = from + view.x * (_side + TIGHT.x * _tight) + Vector3.UP * (0.05 + TIGHT.y * _tight)
	var line: Vector3 = view.z * _want
	var climbs: bool = person.on_stairs() > 0.5 and _pace.y > 0.25 and view.z.dot(_pace) < 0.0
	_under = move_toward(_under, UNDER if climbs else 0.0, delta * 0.7)
	line -= Vector3.UP * _under
	# Walking, there is a post to miss. Seated there is no hurry, and any haste would show.
	var hurry: Vector3 = Vector3(5.0, 0.4, 3.0) if state == &"Seated" else Vector3(20.0, 1.4, 40.0)
	_dodge_to = _aside(shoulder, line, view.x)
	_dodge_speed = move_toward(_dodge_speed, clampf((_dodge_to - _dodge) * hurry.x, -hurry.y, hurry.y), delta * hurry.z)
	_dodge += _dodge_speed * delta
	shoulder += view.x * _dodge
	var over: Vector3 = shoulder - from
	shoulder = from + over * _clear(from, over)
	var free: float = _behind(shoulder, line, delta) * _want
	line += Vector3.UP * _over
	var doors: Array[Door] = _doors_near(from, line)
	var back: float = _back
	# In at once, so that nothing is seen through; out again gently.
	var soon: float = _foreseen(shoulder, line) * _want
	if soon < minf(free, _back):
		_back = minf(free, lerpf(_back, soon, 1.0 - exp(-4.5 * delta)))
	else:
		_back = minf(free, lerpf(_back, minf(free, soon), 1.0 - exp(-3.5 * delta)))
	_back = minf(_back, _turned_in(from, over, view.x, line, back, doors, delta))
	_back *= _in_sight(shoulder, line / _want * _back, doors)
	var at: Vector3 = shoulder + line / _want * _back
	at = _keep_side_of_water(at, state)
	var roll: Basis = Basis(Vector3.BACK, _player.camera_roll())
	var there: Transform3D = Transform3D(view * roll, at)
	_glance = lerp_angle(_glance, _to_her(there, person) if person.mode == Person.Mode.GROUND else 0.0, 1.0 - exp(-9.0 * delta))
	there.basis = Basis(Vector3.UP, _glance) * there.basis
	if c >= 1.0:
		there = eye
	elif c > 0.0:
		there = there.interpolate_with(eye, c)
	if _director == null:
		_director = get_tree().get_first_node_in_group(&"graphics_director") as GraphicsDirector
	portrait.usual_light = _director.eyes.exposure if _director != null else 1.0
	global_transform = portrait.update(there, delta)
	fov = portrait.fov(fov)
	focus.update(self, person, portrait.nearness(), delta)
	var gap: float = person.distance_to_view(global_position)
	person.ghost = maxf(1.0 - smoothstep(FADE.x, FADE.y, gap), smoothstep(0.55, 0.9, close))

## How far the view has to turn, to the left, for her head to stay in the picture.
func _to_her(there: Transform3D, person: Person) -> float:
	var at: Vector3 = there.affine_inverse() * person.eyes()
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var half: float = atan(tan(deg_to_rad(fov) * 0.5) * screen.x / maxf(screen.y, 1.0))
	var off: float = atan2(-at.x, maxf(-at.z, 0.02))
	return clampf(signf(off) * maxf(absf(off) - half * KEEPS.x, 0.0), -KEEPS.y, KEEPS.y)

## What the view turns about: a point at her neck, that never jumps even when she does.
func _find_pivot(person: Person, delta: float) -> void:
	var state: StringName = _player.state_name()
	var at: Vector3
	var high: float = 1.46
	match person.mode:
		Person.Mode.SEAT:
			at = person.position_now()
			high = 0.0
			var head: Vector3 = person.eyes()
			at = Vector3(head.x, head.y - 0.10, head.z)
		Person.Mode.SWIM:
			high = Player.EYE_HEIGHT - (0.08 if state == &"Underwater" else 0.0)
			at = person.position_now()
		Person.Mode.SLIDE:
			high = 0.72
			at = person.position_now()
		Person.Mode.CLIMB:
			at = person.position_now()
		_:
			high = 1.02 if _player.crouching else 1.46
			at = person.position_now()
	_high = lerpf(_high, high, 1.0 - exp(-5.0 * delta))
	var next: Vector3 = at + Vector3.UP * _high
	if _was.is_finite():
		var jump: Vector3 = next - _was
		_pace = _pace.lerp((jump / maxf(delta, 0.001)).limit_length(4.0), 1.0 - exp(-7.0 * delta))
		if jump.length() > 0.35:
			_slip -= jump
	else:
		_back = _want
	_was = next
	if _slip.length() > 6.0:
		_slip = Vector3.ZERO
	_slip *= exp(-4.2 * delta)
	pivot = next + _slip

## How far up from a place there is room for the view to begin.
func _crowded(from: Vector3, radius: float) -> float:
	_shape.radius = radius
	_query.exclude = [_player.get_rid()]
	_query.motion = Vector3.ZERO
	var under: float = 0.0
	var found: float = 0.0
	for up: float in [0.0, 0.04, 0.08, 0.12, 0.16, 0.20, 0.26, 0.32, 0.40, 0.50]:
		if _empty(from + Vector3.UP * up):
			found = up
			break
		under = up
	# Then to a few millimetres, so that it follows her smoothly rather than in steps.
	if found > 0.0:
		for i: int in 4:
			var half: float = (under + found) * 0.5
			if _empty(from + Vector3.UP * half):
				found = half
			else:
				under = half
		found += 0.004
	_shape.radius = RADIUS
	return found

func _empty(at: Vector3) -> bool:
	_query.transform = Transform3D(Basis.IDENTITY, at)
	return get_world_3d().direct_space_state.intersect_shape(_query, 1).is_empty()

## How far to slide aside so that the view passes a post or the corner of a shelf. It feels a hand's width wider
## than the view is, so there is time to move before anything catches. 0 if nothing is near, or if it is a wall she is walking by.
func _aside(from: Vector3, line: Vector3, side: Vector3) -> float:
	# On stairs, a side that works is kept: changing would bring the view past the rail, right up to her.
	if _player.person.on_stairs() > 0.5 and absf(_dodge) > 0.04 and _clear(from + side * _dodge, line) * line.length() > 1.0 \
			and _open(from + side * _dodge + _pace * 0.4, line) * line.length() > 1.0:
		return _dodge
	_shape.radius = RADIUS + 0.12
	var best: float = 0.0
	# One that will still be free a moment later is better than one that is only free now.
	var on: Vector3 = _pace * 0.4 if _player.person.mode == Person.Mode.GROUND else Vector3.ZERO
	var found: bool = false
	# Towards her first: the other way there may be a post to cross.
	for off: float in [0.0, _dodge, -0.16, 0.16, -0.32, 0.32]:
		if _open(from + side * off, line) > 0.95 and (absf(off) < 0.1 or _sees_her(from + side * off + line)) and (on.length() < 0.1 or _open(from + side * off, on) > 0.95):
			if not found:
				best = off
				found = true
			if on.length() < 0.1 or _open(from + side * off + on, line) > 0.95:
				best = off
				break
	# Nowhere is free all the way back, but a post she is about to pass can still be stepped round.
	if not found and on.length() > 0.1:
		_shape.radius = LENS + 0.05
		var top: float = 0.0
		for off: float in [0.0, _dodge, -0.12, 0.12, -0.24, 0.24]:
			var way: float = minf(_open(from + side * off, line), _open(from + side * off + on, line)) - absf(off) * 0.4
			if off == 0.0:
				way += 0.15
			elif off == _dodge:
				way += 0.08
			elif way > top:
				way *= _clear(from, side * off) * _open(from + side * off, on)
			if way > top:
				top = way
				best = off
	_shape.radius = RADIUS
	# Turning to sit down with a wall close behind the view, on stairs with the handrail rising behind her shoulder, or
	# standing with an open door at her back: step away from it rather than into her.
	var still: bool = _player.person.mode == Person.Mode.GROUND and _pace.length() < 0.25 and _door_behind(from, line)
	if best == 0.0 and (_player.person.mode == Person.Mode.SEAT or _player.person.on_stairs() > 0.5 or still):
		var most: float = _clear(from, line) * line.length()
		if most < 1.1:
			most += 0.25
			for off: float in [_dodge, 0.35, -0.35, 0.55, -0.55, -0.2]:
				var free: float = _open(from + side * off, line) * line.length() * _clear(from, side * off) * _open(from + side * off, on)
				if free > most + 0.05 and _sees_her(from + side * off + line.limit_length(free)):
					most = free
					best = off
	return best

## Whether nothing solid would stand between that place and her: neither her head nor her neck.
func _sees_her(at: Vector3) -> bool:
	var was: float = _shape.radius
	_shape.radius = LENS
	var clear: bool = _clear(pivot, at - pivot) > 0.98 and _clear(_player.person.eyes(), at - _player.person.eyes()) > 0.98
	_shape.radius = was
	return clear

func _door_behind(from: Vector3, line: Vector3) -> bool:
	var free: float = _clear(from, line)
	if free > 0.95:
		return false
	_query.motion = Vector3.ZERO
	_query.transform = Transform3D(Basis.IDENTITY, from + line * free + line.normalized() * 0.05)
	return get_world_3d().direct_space_state.intersect_shape(_query, 4).any(func(hit: Dictionary) -> bool: return hit["collider"] is Door)

## The same for a view of another size, asked for by the portrait.
func clear_way(from: Vector3, move: Vector3, radius: float) -> float:
	_shape.radius = radius
	var free: float = _clear(from, move)
	_shape.radius = RADIUS
	return free

## How much of a move the view can make before it meets something, 0 to 1.
func _clear(from: Vector3, move: Vector3) -> float:
	if move.length() < 0.01:
		return 1.0
	var skip: Array[RID] = [_player.get_rid()]
	# A door swinging past would otherwise throw the view into her face.
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		if (d as Door).is_moving():
			skip.append((d as Door).get_rid())
	_query.exclude = skip
	_query.transform = Transform3D(Basis.IDENTITY, from)
	_query.motion = move
	var hit: PackedFloat32Array = get_world_3d().direct_space_state.cast_motion(_query)
	return hit[0] if not hit.is_empty() else 1.0

## The same, but 0 from a place that is already inside something, which a cast takes for free.
func _open(from: Vector3, move: Vector3) -> float:
	_query.motion = Vector3.ZERO
	return _clear(from, move) if _empty(from) else 0.0

## The view stays on the same side of the surface as she does.
func _keep_side_of_water(at: Vector3, state: StringName) -> Vector3:
	var water: WaterVolume = _player.water
	if water == null:
		return at
	if state == &"Underwater":
		at.y = minf(at.y, water.surface_y - 0.16)
	elif water.contains(Vector3(at.x, water.surface_y - 0.1, at.z), 0.3):
		at.y = maxf(at.y, water.surface_y + 0.17)
	return at

## How much of the way back will be free a little further on, 0 to 1: the edge of the floor above as she comes up
## through it, or a post she is about to pass.
func _foreseen(shoulder: Vector3, line: Vector3) -> float:
	var go: Vector3 = _pace * FORESEES
	if go.length() < 0.15 or _player.person.mode != Person.Mode.GROUND:
		return 1.0
	var least: float = 1.0
	_shape.radius = LENS
	var reach: float = _clear(shoulder, go)
	for part: float in [0.35, 0.7, 1.0]:
		if part <= reach:
			least = minf(least, _open(shoulder + go * part, line))
	_shape.radius = RADIUS
	return least

## Whatever the view is about to be turned into, or behind, it comes in for before it gets there, just fast enough to
## be there in time. How far back it may be now.
func _turned_in(from: Vector3, over: Vector3, side: Vector3, line: Vector3, back: float, doors: Array[Door], delta: float) -> float:
	var yaw: float = _player.view_yaw()
	var rate: float = wrapf(yaw - _yaw_was, -PI, PI) / maxf(delta, 0.001) if is_finite(_yaw_was) else 0.0
	_yaw_was = yaw
	_turning = lerpf(_turning, clampf(rate, -5.0, 5.0), 1.0 - exp(-30.0 * delta))
	if absf(_turning) < 0.25 or _player.person.mode != Person.Mode.GROUND:
		return INF
	var most: float = INF
	for part: float in [0.15, 0.3, 0.5, 0.75, 1.0]:
		var turn: Basis = Basis(Vector3.UP, _turning * TURNS * part)
		var then: Vector3 = turn * line
		# It may be on its way to the side as well.
		var off: Vector3 = turn * (over + side * (move_toward(_dodge, _dodge_to, absf(_dodge_speed) * TURNS * part) - _dodge))
		_shape.radius = RADIUS
		var at: Vector3 = from + off * _clear(from, off)
		_shape.radius = LENS
		var free: float = _clear(at, then)
		if free < 0.98:
			# What it would only graze it rises over, if there is room for all of it up there.
			_shape.radius = RADIUS
			if _clear(at, then + Vector3.UP * maxf(OVER - _over, 0.0)) >= 0.98:
				free = 1.0
			_shape.radius = LENS
		var room: float = minf(free, _in_sight(at, then, doors)) * _want
		if room < back:
			most = minf(most, back - (back - room) * minf(delta / (TURNS * part), 1.0))
	_shape.radius = RADIUS
	return most

## The doors standing open near the way back, which could come between her and the view.
func _doors_near(from: Vector3, line: Vector3) -> Array[Door]:
	var near: Array[Door] = []
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		var door: Door = d as Door
		if not door.is_moving() and door.is_open and door.global_position.distance_to(from) < line.length() + 1.2:
			near.append(door)
	return near

## How far back the view can go before an open door hides her head, 0 to 1. A post passes by; a door would stay there.
func _in_sight(shoulder: Vector3, line: Vector3, doors: Array[Door]) -> float:
	if doors.is_empty() or not _door_hides(shoulder + line, doors):
		return 1.0
	var clear: float = 0.0
	var hidden: float = 1.0
	for i: int in 6:
		var half: float = (clear + hidden) * 0.5
		if _door_hides(shoulder + line * half, doors):
			hidden = half
		else:
			clear = half
	return clear

func _door_hides(at: Vector3, doors: Array[Door]) -> bool:
	var eyes: Vector3 = _player.person.eyes()
	var aside: Vector3 = (at - eyes).cross(Vector3.UP).normalized() * 0.04
	# Seen edge on, a door would fit between lines further apart than it is thick.
	for from: Vector3 in [eyes, eyes - aside, eyes + aside]:
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, at, 1, [_player.get_rid()]))
		var door: Door = hit.get("collider") as Door
		if door != null and door in doors:
			return true
	return false

## How far her walking carries the view: behind her as she goes, and a little to the side she is making for.
func _drifting(person: Person, view: Basis) -> Vector3:
	if person.mode != Person.Mode.GROUND or person.on_stairs() > 0.5:
		return Vector3.ZERO
	var going: Vector3 = _player.velocity * Vector3(1.0, 0.0, 1.0)
	var across: Vector3 = view.x * going.dot(view.x)
	return (across * LEADS - (going - across) * TRAILS).limit_length(GIVES)

## How much of the way back is free, 0 to 1. Something that only grazes the view, such as the top of a chair she is
## sinking into or the edge of a deck, doesn't pull it in: it rises until it is well clear. Only what would come before
## the lens itself brings it in, and that at once.
func _behind(shoulder: Vector3, line: Vector3, delta: float) -> float:
	var over: float = 0.0
	if _clear(shoulder, line) < 0.98:
		for up: float in [0.08, 0.16, 0.25, OVER]:
			if _clear(shoulder, line + Vector3.UP * up) >= 0.98:
				over = up + 0.03
				break
	# Once up it stays until there is room to spare, or it would bob as she breathes.
	if over < _over and over > 0.0 or over == 0.0 and _over > 0.0 and _clear(shoulder, line + Vector3.UP * maxf(_over - 0.06, 0.0)) < 0.98:
		over = _over
	_over = move_toward(_over, over, delta * (RISES if over > _over else RISES * 0.3))
	var way: Vector3 = line + Vector3.UP * _over
	var roomy: float = _clear(shoulder, way)
	if roomy >= 0.98:
		return roomy
	_shape.radius = LENS
	var bare: float = _clear(shoulder, way)
	_shape.radius = RADIUS
	# Where the lens would pass but the view as a whole would not, it comes in too, but takes its time.
	return bare if bare < 0.98 or over <= 0.0 else maxf(roomy, minf(bare, _back / _want))

## The best direction to watch a seat from, as a yaw: clear of walls, and not from straight in front.
func yaw_for_seat(eye: Vector3, facing: float, now: float) -> float:
	var best: float = now
	var top: float = -INF
	for off: float in [0.45, -0.45, 0.85, -0.85, 1.25, -1.25, 1.7, -1.7, 2.15, -2.15, 2.6, -2.6]:
		var yaw: float = facing + off
		var view: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.16)
		# Clear of things where she sits, and from where she stands and turns to get there.
		var room: float = _clear(eye, view.z * 2.2) * 2.2
		for step: float in [0.5, 1.0]:
			var on_way: Vector3 = (eye + Vector3.UP * 0.35).lerp(pivot, step) if pivot.distance_to(eye) < 1.8 else eye
			room = minf(room, 0.4 + _clear(on_way, view.z * 2.2) * 2.2)
		var score: float = minf(room, 2.0) - 0.16 * absf(off) - 0.10 * absf(wrapf(yaw - now, -PI, PI))
		if score > top:
			top = score
			best = yaw
	return best
