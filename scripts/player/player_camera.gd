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

## The same at a full jog; standing still it is as near as BACK has it.
const JOGS_BACK: float = 2.38

## 1 seeing through her eyes, 0 watching her.
var close: float = 0.0
## Where the view turns about.
var pivot: Vector3 = Vector3.ZERO

## The close look at her by the fire.
var portrait: Portrait
## What is sharp and what is soft.
var focus: Focus
## Turns the view to show what she does by herself.
var director: Director

var _player: Player
var _graphics: GraphicsDirector
var _slip: Vector3 = Vector3.ZERO
var _was: Vector3 = Vector3.INF
var _back: float = 2.0
var _want: float = 2.0
var _want_speed: float = 0.0
var _side_speed: float = 0.0
## How far the view turns about the middle of her chest, wherever that goes, instead of a place over her feet: 0 to 1.
var _held: float = 0.0
var _chest: Vector3 = Vector3.INF
## Her eyes while she does something by herself, and what is left of the way over to them.
var _by_herself: bool = false
var _eye_was: Vector3 = Vector3.INF
var _eye_off: Vector3 = Vector3.ZERO
var _side: float = 0.3
var _high: float = 1.45
## Raised by this much, to be clear of a chair back or whatever else her head is against.
var _lift: float = 0.0
var _lowers: bool = false
var _lift_speed: float = 0.0
## Slid this far to the side, to pass a corner that would otherwise catch the view.
var _dodge: float = 0.0
var _dodge_speed: float = 0.0
## Raised at the back, to see over something low behind her.
var _over: float = 0.0
## Where her walking has carried the view, off its place.
var _drift: Vector3 = Vector3.ZERO
## Lowered at the back, on the way up a stair.
var _under: float = 0.0
## How fast she is getting along, up and down as well.
var _pace: Vector3 = Vector3.ZERO
## How little room there is behind her, 0 to 1.
var _tight: float = 0.0
## Turned this far towards her.
var _glance: float = 0.0
var _shape: SphereShape3D = SphereShape3D.new()
var _query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()

func _ready() -> void:
	_player = get_node(^"../..") as Player
	portrait = Portrait.new(self, _player)
	director = Director.new(_player)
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
	eye.origin = _through(person, eye.origin, delta)
	_find_pivot(person, delta)
	var view: Basis = Basis(Vector3.UP, _player.view_yaw()) * Basis(Vector3.RIGHT, _player.pitch)
	var state: StringName = _player.state_name()
	var zoom: float = maxf(Settings.camera_distance, 0.3)
	# Both gather way and come to rest, so that a change of what she does never shows as a tug.
	var usual: float = BACK.get(state, 2.2)
	if state == &"Walking":
		usual = lerpf(usual, JOGS_BACK, smoothstep(_player.walk_speed, _player.jog_speed, person.speed_now()))
	var far: float = director.back(usual) * zoom
	_want_speed = _drawn(_want_speed, far - _want, 9.0, 6.0, delta)
	_want += _want_speed * delta
	var over: float = director.side(0.0 if state == &"SlideRiding" or state == &"Underwater" or state == &"SurfaceSwimming" or state == &"Seated" else 0.30 * minf(zoom, 1.2))
	_side_speed = _drawn(_side_speed, over - _side, 14.0, 7.5, delta)
	_side += _side_speed * delta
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
	_dodge_speed = move_toward(_dodge_speed, clampf((_aside(shoulder, line, view.x) - _dodge) * hurry.x, -hurry.y, hurry.y), delta * hurry.z)
	_dodge += _dodge_speed * delta
	shoulder += view.x * _dodge
	shoulder = from + (shoulder - from) * _clear(from, shoulder - from)
	var free: float = _behind(shoulder, line, delta) * _want
	line += Vector3.UP * _over
	# In at once, so that nothing is seen through; out again gently.
	var soon: float = _foreseen(shoulder, line) * _want
	if person.mode != Person.Mode.GROUND:
		# On her way to a chair it has somewhere to be: only a little nearer, not up against her.
		soon = maxf(soon, minf(1.3, _want))
	if soon < minf(free, _back):
		_back = minf(free, lerpf(_back, soon, 1.0 - exp(-4.5 * delta)))
	else:
		_back = minf(free, lerpf(_back, minf(free, soon), 1.0 - exp(-3.5 * delta)))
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
	if _graphics == null:
		_graphics = get_tree().get_first_node_in_group(&"graphics_director") as GraphicsDirector
	portrait.usual_light = _graphics.eyes.exposure if _graphics != null else 1.0
	global_transform = portrait.update(there, delta)
	fov = portrait.fov(fov)
	focus.update(self, person, portrait.nearness(), delta)
	var gap: float = person.distance_to_view(global_position)
	person.ghost = maxf(1.0 - smoothstep(FADE.x, FADE.y, gap), smoothstep(0.55, 0.9, close))

## Where her eyes are, for the view through them: while she does something by herself they go where her head goes, not where
## the player already stands. Either way over is eased.
func _through(person: Person, usual: Vector3, delta: float) -> Vector3:
	var by_herself: bool = person.acting() != &""
	var at: Vector3 = person.eyes() if by_herself else usual
	if by_herself != _by_herself:
		_by_herself = by_herself
		_eye_off = _eye_was - at if _eye_was.is_finite() and _eye_was.distance_to(at) < 3.0 else Vector3.ZERO
	_eye_off *= exp(-5.0 * delta)
	_eye_was = at + _eye_off
	return _eye_was

## The speed of something on a spring, a moment later. Worked out from where it will be, not where it was, so that a
## picture that takes a third of a second can't throw it.
func _drawn(speed: float, left: float, pull: float, damping: float, delta: float) -> float:
	return (speed + left * pull * delta) / (1.0 + damping * delta + pull * delta * delta)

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
		_:
			high = 1.02 if _player.crouching else 1.46
			at = person.position_now()
	_high = lerpf(_high, high, 1.0 - exp(-5.0 * delta))
	var next: Vector3 = at + Vector3.UP * _high
	# In the middle of something, her feet say little about where she is. Her chest goes about a good deal, though, and
	# the view follows that a little late.
	var doing: bool = person.act_time() >= 0.0 or person.mode == Person.Mode.SLIDE or director.is_showing(&"use")
	var chest: Vector3 = person.chest() + Vector3.UP * 0.10
	_chest = _chest.lerp(chest, 1.0 - exp(-(16.0 if person.mode == Person.Mode.SLIDE else 6.5) * delta)) if _chest.is_finite() and _chest.distance_to(chest) < 1.0 else chest
	_held = move_toward(_held, 1.0 if doing else 0.0, delta * 1.8)
	next = next.lerp(_chest, smoothstep(0.0, 1.0, _held))
	if director.above_water():
		# However deep she goes, it keeps to the place over her.
		for node: Node in get_tree().get_nodes_in_group(&"water"):
			var over: WaterVolume = node as WaterVolume
			if over.contains(Vector3(next.x, over.surface_y - 0.1, next.z)) and next.y > over.surface_y - over.depth:
				var least: float = over.surface_y + 0.10
				next.y = least + maxf(next.y - least, 0.0) if next.y > least + 0.3 else least + 0.3 * exp((next.y - least - 0.3) / 0.3)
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
	if director.above_water():
		for node: Node in get_tree().get_nodes_in_group(&"water"):
			var under: WaterVolume = node as WaterVolume
			if under.contains(Vector3(at.x, under.surface_y - 0.1, at.z), 0.3) and at.y > under.surface_y - under.depth:
				at.y = maxf(at.y, under.surface_y + 0.17)
		return at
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
	if go.length() < 0.15 or not _player.person.afoot():
		return 1.0
	var least: float = 1.0
	_shape.radius = LENS
	var reach: float = _clear(shoulder, go)
	for part: float in [0.35, 0.7, 1.0]:
		if part <= reach:
			least = minf(least, _open(shoulder + go * part, line))
	_shape.radius = RADIUS
	return least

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

## The first of these ways round to look, as a yaw, that leaves room for the view: the free way there, the way there from
## how it looks now, and the order they come in all count.
func clear_yaw(eye: Vector3, facing: float, offs: Array[float], back: float, tipped: float, now: float) -> float:
	var best: float = now
	var top: float = -INF
	# Staying as it is comes last, for where there is no room to go round.
	for i: int in offs.size() + 1:
		var yaw: float = facing + offs[i] if i < offs.size() else now
		var out: Vector3 = (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tipped)).z * back
		var room: float = clear_way(eye, out, RADIUS + 0.10)
		var turn: float = wrapf(yaw - now, -PI, PI)
		# On the way round as well, or it would be squeezed past something.
		var by: float = 1.0
		for part: float in [0.25, 0.5, 0.75, 0.9]:
			by = minf(by, clear_way(eye, (Basis(Vector3.UP, now + turn * part) * Basis(Vector3.RIGHT, tipped)).z * back, RADIUS + 0.10))
		var score: float = 3.0 * minf(room, 0.95) + 1.8 * minf(by, 0.95) - 0.07 * i - 0.22 * absf(turn)
		if score > top:
			top = score
			best = yaw
	return best

## The best direction to watch a seat from, as a yaw: clear of walls, and from in front of her but well to one side.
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
		var score: float = minf(room, 2.0) - 0.16 * absf(absf(off) - 1.9) - 0.10 * absf(wrapf(yaw - now, -PI, PI))
		if score > top:
			top = score
			best = yaw
	return best
