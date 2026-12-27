class_name PlayerCamera
extends Camera3D
## The view of her: over the right shoulder, swinging about her as you look around, coming in when
## walls crowd it, and dropping back into her own eyes to look at something closely.

const RADIUS: float = 0.15
## Nearer than this she starts to fade; nearer than the first she is not drawn at all.
const FADE: Vector2 = Vector2(0.36, 0.80)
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
var _slip: Vector3 = Vector3.ZERO
var _was: Vector3 = Vector3.INF
var _back: float = 2.0
var _want: float = 2.0
var _side: float = 0.3
var _high: float = 1.45
## Raised by this much, to be clear of a chair back or whatever else her head is against.
var _lift: float = 0.0
## Slid this far to the side, to pass a corner that would otherwise catch the view.
var _dodge: float = 0.0
var _dodge_speed: float = 0.0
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
	elif room < _lift - 0.025 or room <= 0.0:
		_lift = move_toward(_lift, room, delta * 0.25)
	if room > 0.0:
		_lift = maxf(_lift, _crowded(pivot, RADIUS + 0.01))
	pivot.y += _lift
	var from: Vector3 = pivot
	var shoulder: Vector3 = from + view.x * _side + Vector3.UP * 0.05
	var line: Vector3 = view.z * _want
	_dodge_speed = move_toward(_dodge_speed, clampf((_aside(shoulder, line, view.x) - _dodge) * 20.0, -1.4, 1.4), delta * 40.0)
	_dodge += _dodge_speed * delta
	shoulder += view.x * _dodge
	shoulder = from + (shoulder - from) * _clear(from, shoulder - from)
	var free: float = _clear(shoulder, line) * _want
	# In at once, so that nothing is seen through; out again gently.
	_back = minf(free, lerpf(_back, free, 1.0 - exp(-3.5 * delta)))
	var at: Vector3 = shoulder + view.z * _back
	at = _keep_side_of_water(at, state)
	var roll: Basis = Basis(Vector3.BACK, _player.camera_roll())
	var there: Transform3D = Transform3D(view * roll, at)
	if c >= 1.0:
		there = eye
	elif c > 0.0:
		there = there.interpolate_with(eye, c)
	global_transform = portrait.update(there, delta)
	fov = portrait.fov(fov)
	focus.update(self, person, portrait.nearness(), delta)
	var gap: float = person.distance_to_view(global_position)
	person.ghost = maxf(1.0 - smoothstep(FADE.x, FADE.y, gap), smoothstep(0.55, 0.9, close))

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
	if _player.person.on_stairs() > 0.5 and absf(_dodge) > 0.04 and _clear(from + side * _dodge, line) * line.length() > 1.0:
		return _dodge
	_shape.radius = RADIUS + 0.12
	var best: float = 0.0
	for off: float in [0.0, _dodge, 0.16, -0.16, 0.32, -0.32]:
		if _clear(from + side * off, line) > 0.95:
			best = off
			break
	_shape.radius = RADIUS
	# Turning to sit down with a wall close behind the view, or on stairs with the handrail rising behind her
	# shoulder: step away from it rather than into her.
	if best == 0.0 and (_player.person.mode == Person.Mode.SEAT or _player.person.on_stairs() > 0.5):
		var most: float = _clear(from, line) * line.length()
		if most < 1.1:
			most += 0.25
			for off: float in [_dodge, 0.35, -0.35, 0.55, -0.55, -0.2]:
				var free: float = _clear(from + side * off, line) * line.length() * _clear(from, side * off)
				if free > most + 0.05:
					most = free
					best = off
	return best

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
