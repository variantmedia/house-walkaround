class_name Player
extends CharacterBody3D
## Where she is and what she is doing. Movement lives in the child states; this holds the shared
## physics helpers, water queries, view angles and interaction. Person gives it a body to look at,
## and PlayerCamera watches her. The node's own yaw is where you look, not where she faces.

# Sent by her states, and heard by the audio, the water and her body.
@warning_ignore_start("unused_signal")
signal state_changed(state: StringName)
signal jumped
signal landed(speed: float)
signal splashed(strength: float)
signal surfaced
signal submerged_changed(under: bool)
signal slide_started
signal slide_ended
@warning_ignore_restore("unused_signal")
signal prompt_changed(text: String)
signal stepped(surface: StringName, running: bool)
## Something of hers broke the surface there: a foot, a hand.
signal dipped(at: Vector3, strength: float)
## E was pressed at a moment when it counts, with this in reach, or nothing.
signal used(target: Node)

## Physics frames that a sudden change of the stick has to last.
const MEANT: int = 4
const EYE_HEIGHT: float = 1.62
const CROUCH_EYE: float = 1.05
const SEATED_EYE: float = 0.72
const FLOAT_EYE_CLEARANCE: float = 0.16
const SWIM_ENTER_DEPTH: float = 1.28
const SWIM_EXIT_DEPTH: float = 1.12
const STEP_HEIGHT: float = 0.34
const STAND_HEIGHT: float = 1.72
const RADIUS: float = 0.26

@export var walk_speed: float = 1.6
@export var run_speed: float = 3.7
@export var swim_speed: float = 1.7
@export var dive_speed: float = 2.1
@export var jump_velocity: float = 4.1
@export var gravity: float = 11.5
@export var ground_accel: float = 10.0
## The hardest she can push off or brake, in metres a second, each second.
@export var most_push: float = 12.0
@export var air_accel: float = 2.6
@export var swim_accel: float = 2.4

## While the view is turned for you, the stick goes on meaning what it meant when you pushed it: this much is added to
## the way you look to get the way she goes.
var steer: float = 0.0
var _stick: Vector2 = Vector2.ZERO
var _doubt_since: int = -1
var pitch: float = 0.0
var camera_roll_target: float = 0.0
var head_height_target: float = EYE_HEIGHT
var crouching: bool = false
var water: WaterVolume
var spawn_transform: Transform3D

var _state: PlayerState
var _head_height: float = EYE_HEIGHT
var _smooth_offset: float = 0.0
## How far the last stair threw her forward of where a steady climb would have her.
var _ahead: Vector3 = Vector3.ZERO
var _ahead_was: Vector3 = Vector3.ZERO
var _eye_offset: float = 0.0
var _roll: float = 0.0
var _bob_phase: float = 0.0
var _stride: float = 0.0
var _prompt: String = ""
var _target: Node
var _air_speed: float = 1.6
var _use_in: float = -1.0
var _using: Node
var _can_leap: bool = false
## What she is walking up to before she touches it, how near she wants to be, and how long she keeps trying.
var _walk_up: Callable = Callable()
var _stand_off: float = 0.6
## The way she is about to jump into the water, or nowhere.
var _leap_to: Vector3 = Vector3.INF
var _walk_left: float = 0.0
var _stall: float = 0.0
## Stepping out of the way of a door that opens toward her.
var _back: Vector3 = Vector3.ZERO
var _back_left: float = 0.0
var _probe: SphereShape3D = SphereShape3D.new()

@onready var _shape: CollisionShape3D = $Shape
@onready var _body_shape: CylinderShape3D = _shape.shape
@onready var head: Node3D = $Head
@onready var camera: PlayerCamera = $Head/Camera
@onready var person: Person = get_node_or_null(^"Person")
@onready var _ray: RayCast3D = $Head/InteractRay
@onready var _states: Node = $States

func _ready() -> void:
	add_to_group(&"player")
	spawn_transform = global_transform
	for child: Node in _states.get_children():
		(child as PlayerState).player = self
	InputRouter.interact_pressed.connect(_on_interact)
	_state = _states.get_node(^"Walking")
	_state.enter(&"")
	if person != null:
		person.foot_down.connect(_on_foot_down)
		person.acted.connect(_on_acted)
		surfaced.connect(_on_surfaced)

func _physics_process(delta: float) -> void:
	refresh_water()
	_update_crouch()
	_state.physics_update(delta)
	_update_steps(delta)
	_update_target()
	_update_use(delta)
	if global_position.y < -14.0:
		reset_to_spawn()

func _process(delta: float) -> void:
	var look: Vector2 = InputRouter.consume_look()
	_state.apply_look(look)
	if person != null:
		camera.director.feel(look, delta)
		_hold_course(camera.director.update(delta), delta)
	_head_height = lerpf(_head_height, head_height_target, 1.0 - exp(-9.0 * delta))
	_smooth_offset = lerpf(_smooth_offset, 0.0, 1.0 - exp(-13.0 * delta))
	_eye_offset = lerpf(_eye_offset, 0.0, 1.0 - exp(-13.0 * delta))
	_roll = lerpf(_roll, camera_roll_target, 1.0 - exp(-5.0 * delta))
	var bob: Vector2 = Vector2.ZERO
	if Settings.head_bob and is_grounded_state():
		var amount: float = clampf(Vector2(velocity.x, velocity.z).length() / run_speed, 0.0, 1.0)
		bob = Vector2(cos(_bob_phase * 0.5) * 0.012, sin(_bob_phase) * 0.022) * amount
	head.position = Vector3(bob.x, _head_height + _smooth_offset + _eye_offset + bob.y, 0.0)
	head.rotation = Vector3(pitch, 0.0, _roll)

## Turning the view for you doesn't turn her out of her way while you hold the stick.
func _hold_course(turned: float, delta: float) -> void:
	if InputRouter.move_vector().length() < 0.1 and not person.busy():
		steer = 0.0
		return
	steer = wrapf(steer - turned, -PI, PI)
	if not camera.director.leads():
		steer = move_toward(steer, 0.0, delta * 0.9)

# --- State machine ---------------------------------------------------------

func change_state(next: StringName) -> void:
	var previous: StringName = _state.name
	if previous == next:
		return
	_state.exit(next)
	_state = _states.get_node(NodePath(next))
	_state.enter(previous)
	state_changed.emit(next)

func state_name() -> StringName:
	return _state.name

## Still going down from a jump into the water, or being brought up again by it.
func is_plunging() -> bool:
	return state_name() == &"Underwater" and _state.get(&"plunged") == true

func is_grounded_state() -> bool:
	return _state is GroundState

func ride_slide(slide: Waterslide) -> void:
	if state_name() == &"SlideRiding":
		return
	var s: Node = _states.get_node(^"SlideRiding")
	s.call(&"begin", slide)
	change_state(&"SlideRiding")

func sit(seat: Seat) -> void:
	if state_name() == &"Seated":
		return
	var s: Node = _states.get_node(^"Seated")
	s.call(&"begin", seat)
	change_state(&"Seated")

## Up it from the ground, or down it from the top.
func climb_ladder(ladder: Ladder) -> void:
	if state_name() == &"Climbing" or person == null or not is_grounded_state():
		return
	_states.get_node(^"Climbing").call(&"begin", ladder)
	change_state(&"Climbing")

func reset_to_spawn() -> void:
	velocity = Vector3.ZERO
	if state_name() != &"Walking":
		change_state(&"Walking")
	global_transform = spawn_transform
	pitch = 0.0
	_settle()

func teleport(position_: Vector3, yaw: float, pitch_: float = 0.0) -> void:
	velocity = Vector3.ZERO
	if state_name() != &"Walking":
		change_state(&"Walking")
	global_position = position_
	rotation.y = yaw
	pitch = pitch_
	_settle()

## After being put somewhere: nothing glides there from the old place.
func _settle() -> void:
	_smooth_offset = 0.0
	_ahead = Vector3.ZERO
	_ahead_was = Vector3.ZERO
	_eye_offset = 0.0
	_use_in = -1.0
	reset_physics_interpolation()
	if person != null:
		person.snap()
	_walk_up = Callable()
	_leap_to = Vector3.INF
	_back_left = 0.0
	steer = 0.0
	camera.director.stop()
	camera.snap()

# --- Movement helpers ------------------------------------------------------

## A thumb that slips, or crosses from one key to the next, doesn't make her stumble: a stop or a sharp turn counts only
## once it has lasted a few frames. Setting off, gentle turns and looking about are at once.
func _meant(stick: Vector2) -> Vector2:
	var sudden: bool = _stick.length() > 0.3 and is_grounded_state() and Vector2(velocity.x, velocity.z).length() > 0.6 \
		and (stick.length() < 0.1 or stick.normalized().dot(_stick.normalized()) < 0.5)
	if not sudden:
		_doubt_since = -1
		_stick = stick
	elif _doubt_since < 0:
		_doubt_since = Engine.get_physics_frames()
	elif Engine.get_physics_frames() - _doubt_since >= MEANT:
		_doubt_since = -1
		_stick = stick
	return _stick

func wish_direction() -> Vector3:
	if person != null and person.busy():
		return Vector3.ZERO
	var i: Vector2 = _meant(InputRouter.move_vector())
	var course: Basis = Basis(Vector3.UP, rotation.y + steer)
	var asked: Vector3 = (course.x * i.x - course.z * i.y).limit_length(1.0)
	if i.length() > 0.05 and not _on_way_to_door(asked):
		_walk_up = Callable()
		_leap_to = Vector3.INF
		_back_left = 0.0
		return _wait_for_door(asked)
	elif _back_left > 0.0:
		return _back * 0.62
	elif _walk_up.is_valid():
		var to: Vector3 = ((_walk_up.call() as Vector3) - global_position) * Vector3(1.0, 0.0, 1.0)
		if _leap_to.is_finite() and to.length() < 0.06:
			return Vector3.ZERO
		# Right up to a door that will swing away, and no creeping over the last of it.
		var near: bool = _stand_off == DOOR_AWAY
		return to.normalized() * clampf((to.length() - _stand_off) * (2.6 if near else 1.5), 0.32 if near else 0.22, 0.62)
	return asked

## Walking on toward a door you have asked her to open doesn't call it off.
func _on_way_to_door(way: Vector3) -> bool:
	if not _walk_up.is_valid() or not is_instance_valid(_using) or not _using is Door:
		return false
	return way.normalized().dot((_using as Door).way_through(global_position)) > 0.5

## A door that opens away from her is let swing first: she goes into the gap as it widens instead of leaning on the wood.
func _wait_for_door(way: Vector3) -> Vector3:
	var door: Door = _using as Door if is_instance_valid(_using) else null
	if door == null or person == null or not (_use_in >= 0.0 or (door.is_open and door.is_moving())):
		return way
	var through: Vector3 = door.way_through(global_position)
	var ahead: float = way.dot(through)
	if ahead <= 0.0:
		return way
	return way - through * ahead * (1.0 - smoothstep(0.12, 0.70, door.opened()))

## What is left of the last stair to smooth over.
func step_offset() -> float:
	return _smooth_offset

## The same for the ground covered: take this off to get an even climb.
func step_lead() -> Vector3:
	return _ahead_was.lerp(_ahead, Engine.get_physics_interpolation_fraction())

func camera_roll() -> float:
	return _roll

## The view through her own eyes.
func head_transform() -> Transform3D:
	return get_global_transform_interpolated() * head.transform

func view_yaw() -> float:
	return get_global_transform_interpolated().basis.get_euler().y

## True while you see through her eyes instead of watching her.
func first_person() -> bool:
	return person == null or camera.first_person()

func camera_basis() -> Basis:
	return global_basis * Basis(Vector3.RIGHT, pitch)

func camera_forward() -> Vector3:
	return -camera_basis().z

func accelerate_horizontal(target: Vector3, rate: float, delta: float) -> void:
	var flat: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	flat = flat.lerp(Vector3(target.x, 0.0, target.z), 1.0 - exp(-rate * delta))
	velocity.x = flat.x
	velocity.z = flat.z
	if is_on_floor():
		_air_speed = maxf(flat.length(), 1.6)

func air_speed() -> float:
	return _air_speed

## move_and_slide that also climbs ledges up to STEP_HEIGHT.
func move_with_steps(delta: float) -> void:
	var grounded: bool = is_on_floor()
	_ahead_was = _ahead
	var before: Vector3 = global_position
	var flat: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	# Getting onto a stair throws her forward; she gives that back over the next moments, or she would shoot up them.
	var owed: float = _ahead.length()
	var paid: float = minf(owed, flat.length() * delta * 0.9)
	if owed > 0.0:
		_ahead *= 1.0 - maxf(paid, minf(owed, 0.4 * delta) if flat.length() < 0.1 else 0.0) / owed
		if flat.length() > 0.1:
			velocity -= flat.normalized() * paid / delta
	var motion: Vector3 = Vector3(velocity.x, 0.0, velocity.z) * delta
	var vertical: float = velocity.y
	# Walk along an upward slope, not into it, or most of the pace is lost and stairs come in jerks.
	var slope: Vector3 = get_floor_normal() if grounded else Vector3.UP
	var uphill: bool = vertical <= 0.0 and slope.y < 0.98 and slope.y > 0.65 and velocity.dot(Vector3(slope.x, 0.0, slope.z)) < -0.01
	if uphill:
		velocity.y = -(velocity.x * slope.x + velocity.z * slope.z) / slope.y
	move_and_slide()
	if uphill:
		if not is_on_floor():
			apply_floor_snap()
		velocity = Vector3(velocity.x, 0.0, velocity.z)
	if paid > 0.0 and flat.length() > 0.1:
		# Whatever stopped her stops her; otherwise she goes on at the speed she had.
		var kept: float = Vector2(velocity.x, velocity.z).length() * delta / maxf(motion.length(), 1e-5)
		velocity.x = flat.x * minf(kept, 1.0)
		velocity.z = flat.z * minf(kept, 1.0)
	if not grounded or flat.length() < 0.1 or vertical > 0.5:
		return
	var moved: Vector3 = global_position - before
	if Vector2(moved.x, moved.z).length() > motion.length() * 0.75:
		return
	# Not onto the next one before the last is paid for. To the eye she is still moving.
	if owed - paid > flat.length() * delta:
		velocity.x = flat.x
		velocity.z = flat.z
		return
	# Blocked: try the same motion from one step higher, then settle down.
	var result: Transform3D = global_transform
	var start: Transform3D = Transform3D(global_basis, before)
	var up: Vector3 = Vector3.UP * STEP_HEIGHT
	if test_move(start, up):
		return
	var raised: Transform3D = start.translated(up)
	var hit: KinematicCollision3D = KinematicCollision3D.new()
	var over: Transform3D = raised
	var found: bool = false
	# The longer reach is for bevelled risers such as the pool steps.
	for reach: float in [maxf(motion.length(), 0.06), 0.16]:
		var forward: Vector3 = flat.normalized() * reach
		if test_move(raised, forward):
			return
		over = raised.translated(forward)
		if test_move(over, -up * 1.05, hit) and hit.get_normal().y >= 0.7:
			found = true
			break
	if not found:
		return
	result.origin = over.origin + hit.get_travel()
	var rise: float = result.origin.y - before.y
	if rise < 0.01 or rise > STEP_HEIGHT + 0.01:
		return
	global_position = result.origin
	_smooth_offset -= rise
	var leap: Vector3 = (global_position - before) * Vector3(1.0, 0.0, 1.0)
	_ahead += leap.normalized() * maxf(leap.length() - motion.length(), 0.0)
	velocity.x = flat.x
	velocity.z = flat.z
	velocity.y = 0.0
	apply_floor_snap()

func set_swim_shape(swimming: bool) -> void:
	_body_shape.height = 0.95 if swimming else STAND_HEIGHT
	_shape.position.y = STAND_HEIGHT - 0.475 if swimming else STAND_HEIGHT * 0.5

func set_solid(solid: bool) -> void:
	_shape.disabled = not solid

func _update_crouch() -> void:
	if not is_grounded_state():
		if crouching:
			_set_crouch(false)
		return
	var want: bool = InputRouter.descend_held()
	if want and not crouching:
		_set_crouch(true)
	elif crouching and not want and not test_move(global_transform, Vector3.UP * 0.6):
		_set_crouch(false)

func _set_crouch(on: bool) -> void:
	crouching = on
	_body_shape.height = 1.15 if on else STAND_HEIGHT
	_shape.position.y = _body_shape.height * 0.5
	head_height_target = CROUCH_EYE if on else EYE_HEIGHT

## Moves the feet to a floor height without a visible camera pop.
func stand_on(floor_y: float) -> void:
	var from: float = global_position.y
	global_position.y = floor_y + 0.01
	_smooth_offset += from - global_position.y
	velocity.y = 0.0

## Keeps the camera height continuous when the body is about to jump to an eye point.
func hide_height_change(eye: Vector3) -> void:
	_head_height = head_height_target
	_smooth_offset = 0.0
	_eye_offset = clampf(global_position.y + head.position.y - eye.y, -1.2, 1.2)

# --- Water -----------------------------------------------------------------

func refresh_water() -> void:
	water = WaterVolume.find_at(get_tree(), global_position + Vector3.UP * 0.05, EYE_HEIGHT)

func feet_water_depth() -> float:
	return water.surface_y - global_position.y if water != null else -1.0

func eye_water_depth() -> float:
	return water.surface_y - (global_position.y + EYE_HEIGHT) if water != null else -1.0

func floor_height_below() -> float:
	var from: Vector3 = global_position + Vector3.UP * (STAND_HEIGHT - 0.3)
	var hit: Dictionary = _raycast(from, from + Vector3.DOWN * 6.0)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -100.0

## The first solid thing between two places, as intersect_ray gives it.
func first_solid(from: Vector3, to: Vector3) -> Dictionary:
	return _raycast(from, to)

func _raycast(from: Vector3, to: Vector3) -> Dictionary:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, 1, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)

## A standing spot on the pool edge in front of the swimmer, or null.
func find_ledge() -> Variant:
	if water == null:
		return null
	var ahead: Vector3 = -global_basis.z
	for reach: float in [0.55, 0.8, 1.05]:
		var over: Vector3 = global_position + ahead * reach
		over.y = water.surface_y + 1.35
		var hit: Dictionary = _raycast(over, over + Vector3.DOWN * 1.8)
		if hit.is_empty():
			continue
		var spot: Vector3 = hit["position"]
		if spot.y < water.surface_y - 0.05 or (hit["normal"] as Vector3).y < 0.8:
			continue
		if WaterVolume.find_at(get_tree(), spot + ahead * 0.2, 0.0) != null:
			continue
		var place: Transform3D = Transform3D(global_basis, spot + ahead * 0.3 + Vector3.UP * 0.02)
		if not _standing_blocked(place):
			return place.origin
	return null

func _standing_blocked(at: Transform3D, radius: float = RADIUS - 0.03) -> bool:
	var probe: CapsuleShape3D = CapsuleShape3D.new()
	probe.radius = radius
	probe.height = STAND_HEIGHT - 0.1
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = probe
	q.collision_mask = 1
	q.exclude = [get_rid()]
	q.transform = at.translated(Vector3.UP * (STAND_HEIGHT * 0.5 + 0.06))
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## Whether there is floor and room for her at a spot.
func can_stand_at(spot: Vector3, radius: float = RADIUS - 0.03) -> bool:
	if _standing_blocked(Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.02), radius):
		return false
	var under: Dictionary = _raycast(spot + Vector3.UP * 0.4, spot + Vector3.DOWN * 0.25)
	return not under.is_empty()

func try_climb_out() -> bool:
	var spot: Variant = find_ledge()
	if spot == null:
		return false
	var place: Vector3 = spot
	var surface: float = water.surface_y
	if person != null:
		_show_climb(place, atan2(global_position.x - place.x, global_position.z - place.z))
		person.climb(place, surface)
	hide_height_change(place + Vector3.UP * EYE_HEIGHT)
	global_position = place
	velocity = Vector3.ZERO
	dipped.emit(Vector3(place.x, surface, place.z) + global_basis.z * 0.6, 0.12)
	change_state(&"Walking")
	return true

## From the side, low over the water, where you see her arms take her weight; then round behind her as she stands up.
func _show_climb(place: Vector3, on: float) -> void:
	var yaw: float = camera.clear_yaw(place + Vector3.UP * 0.45, on, [1.25, -1.25, 1.55, -1.55, 0.95, -0.95, 1.9, -1.9, 0.6, -0.6], 2.3, -0.12, rotation.y)
	var off: float = wrapf(yaw - on, -PI, PI)
	var shot: Director.Shot = Director.Shot.new(&"climb", func() -> float:
		var s: float = smoothstep(2.0, 3.3, person.act_time()) if person.acting() == &"climb" else 1.0
		return on + lerpf(off, signf(off) * 0.35, s), -0.13)
	camera.director.show(shot.hold().from(2.35, 0.0).at_pace(3.6, 2.6).over_water().for_only(4.4))

# --- Jumping in ------------------------------------------------------------

## How far down the water must go for her to jump into it, and how far beneath her it may lie.
const DIVE_DEPTH: float = 1.40
const DIVE_DROP: float = 1.8
const LEAP: Vector2 = Vector2(2.35, 4.0)

## Where she would go off the edge if there is water enough ahead of her, or null.
func find_leap() -> Variant:
	if not is_grounded_state() or person == null or not is_on_floor() or feet_water_depth() > 0.0:
		return null
	for way: Vector3 in [Basis(Vector3.UP, person.facing) * Vector3.FORWARD, -global_basis.z]:
		for off: float in [0.0, 0.35, -0.35]:
			var out: Vector3 = way.rotated(Vector3.UP, off)
			var edge: float = -1.0
			for i: int in 9:
				var at: Vector3 = global_position + out * (0.12 + 0.1 * i)
				if _water_under(at) != null and _floor_at(at) < global_position.y - 0.4:
					edge = 0.12 + 0.1 * i
					break
			if edge < 0.0:
				continue
			# Deep enough all round where she comes down, and nothing to hit on the way.
			var lands: Vector3 = global_position + out * (edge + 1.45)
			var fits: bool = true
			for by: Vector3 in [Vector3.ZERO, out * 0.5, -out * 0.45, out.cross(Vector3.UP) * 0.45, -out.cross(Vector3.UP) * 0.45]:
				var w: WaterVolume = _water_under(lands + by)
				if w == null or w.surface_y - _floor_at(lands + by) < DIVE_DEPTH:
					fits = false
					break
			if fits and _raycast(global_position + Vector3.UP * 0.35, lands + Vector3.UP * 0.9).is_empty() \
					and _raycast(global_position + Vector3.UP * 1.5, lands + Vector3.UP * 1.6).is_empty():
				return global_position + out * maxf(edge - 0.10, 0.0)
	return null

func _water_under(at: Vector3) -> WaterVolume:
	for node: Node in get_tree().get_nodes_in_group(&"water"):
		var w: WaterVolume = node as WaterVolume
		if w.surface_y < at.y and w.surface_y > at.y - DIVE_DROP and w.contains(Vector3(at.x, w.surface_y - 0.05, at.z)):
			return w
	return null

func _floor_at(at: Vector3) -> float:
	var hit: Dictionary = _raycast(at + Vector3.UP * 0.3, at + Vector3.DOWN * 5.0)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -100.0

## Seconds until she meets water as she falls now, or INF if there is none under her.
func time_to_water() -> float:
	var at: Vector3 = global_position
	var v: Vector3 = velocity
	for i: int in 60:
		at += v / 30.0
		v.y -= gravity / 30.0
		var w: WaterVolume = WaterVolume.find_at(get_tree(), at, 0.0)
		if w != null:
			return (i + 1) / 30.0 if w.surface_y - _floor_at(Vector3(at.x, w.surface_y, at.z)) > SWIM_ENTER_DEPTH else INF
		if _floor_at(at) > at.y:
			return INF
	return INF

## She walks the last step to the edge, then gathers herself and goes.
func jump_in() -> bool:
	var edge: Variant = find_leap()
	if edge == null:
		return false
	var there: Vector3 = edge
	var out: Vector3 = (there - global_position) * Vector3(1.0, 0.0, 1.0)
	_leap_to = out.normalized() if out.length() > 0.04 else Basis(Vector3.UP, person.facing) * Vector3.FORWARD
	_walk_up = func() -> Vector3: return there
	_stand_off = 0.03
	_walk_left = 1.6
	_stall = 0.0
	_show_leap()
	return true

## Half from the front and a little to the side, out over the water she is about to land in.
func _show_leap() -> void:
	var on: float = atan2(-_leap_to.x, -_leap_to.z)
	var over: Vector3 = global_position + _leap_to * 1.4 + Vector3.UP * 0.7
	var yaw: float = camera.clear_yaw(over, on, [2.0, -2.0, 2.3, -2.3, 1.7, -1.7, 1.4, -1.4, 1.0, -1.0], 3.1, -0.16, rotation.y)
	camera.director.show(Director.Shot.new(&"leap", yaw, looks_under.bind(-0.16)).hold().from(3.0, 0.0).at_pace(3.4, 2.8).over_water())

## How far to tip the view so that it keeps her in the picture from over the water, however deep she goes.
func looks_under(usual: float) -> float:
	if water == null:
		return usual
	return usual - 0.30 * smoothstep(0.3, 1.7, water.surface_y - person.chest().y)

## Up again: it stays with her while she gets the water out of her eyes, and is yours from then on.
func _on_surfaced() -> void:
	if camera.director.is_showing(&"leap") or camera.director.is_showing(&"splash") or camera.director.is_showing(&"fall"):
		camera.director.show(Director.Shot.new(&"up", camera.director.shot.yaw, -0.18).hold().from(2.4, 0.0).over_water().for_only(2.2))

# --- Coming down from a height ---------------------------------------------

## Back and to one side, looking down past her to where she is going to land.
func show_fall(fall: Fall) -> void:
	if camera.director.is_showing(&"leap") or camera.director.is_showing(&"splash") or camera.director.is_showing(&"fall"):
		return
	var flat: Vector3 = velocity * Vector3(1.0, 0.0, 1.0)
	var on: float = atan2(-flat.x, -flat.z) if flat.length() > 0.5 else person.facing
	# Out in the open: what she went off is behind her, and would come between them on the way down.
	var yaw: float = camera.clear_yaw(global_position.lerp(fall.at, 0.55) + Vector3.UP * 0.9, on, [1.1, -1.1, 1.5, -1.5, 0.75, -0.75, 1.9, -1.9, 0.45, -0.45], 3.4, -0.45, rotation.y)
	var shot: Director.Shot = Director.Shot.new(&"fall", yaw, func() -> float:
		# Level with her again by the time she is down.
		var high: float = person.position_now().y - fall.at.y
		return lerpf(-0.24, -0.62, smoothstep(0.6, 3.5, high)))
	shot = shot.hold().from(3.5, 0.0).at_pace(3.6, 2.6)
	camera.director.show(shot.over_water() if fall.water != null else shot)

## Stays with her while she picks herself up.
func _show_landing(wet: bool) -> void:
	if not camera.director.is_showing(&"fall"):
		return
	var shot: Director.Shot = Director.Shot.new(&"down", camera.director.shot.yaw, -0.24 if wet else -0.17).hold().from(3.0 if wet else 2.6, 0.0).at_pace(2.6)
	camera.director.show(shot.over_water().for_only(3.6) if wet else shot.for_only(1.9))

## The end of a high fall, if it was one: she takes it her own way. False if it was nothing much.
func land(speed: float, along: Vector3) -> bool:
	if person == null or speed < Fall.HARD or get_floor_normal().y < 0.94:
		return false
	var depth: float = feet_water_depth()
	if depth > 0.9:
		_show_landing(true)
		person.dunk(depth)
	elif depth > 0.35:
		return false
	else:
		_show_landing(false)
		landed.emit(speed)
		person.land(speed, along)
	change_state(&"Landing")
	return true

## The way she is about to jump, or nowhere.
func leap_way() -> Vector3:
	return _leap_to

func _on_acted(what: StringName) -> void:
	if what != &"leap" or not is_grounded_state():
		return
	velocity = _leap_to * LEAP.x + Vector3.UP * LEAP.y
	_air_speed = LEAP.x
	_leap_to = Vector3.INF
	var wait: float = time_to_water()
	person.plunge(wait if is_finite(wait) else 0.75)
	change_state(&"Falling")
	jumped.emit()

# --- Interaction -----------------------------------------------------------

## How far from her eyes something may be and still be used.
const REACH: float = 2.3
## How near she goes to things to use them.
const STAND_OFF: Dictionary[StringName, float] = {&"door": 0.52, &"switch": 0.50, &"leaves": 0.48, &"push": 0.52, &"poke": 0.95}
## A door that swings away from her she can stand right up to, and open without leaning.
const DOOR_AWAY: float = 0.40

func _update_target() -> void:
	var text: String = ""
	_target = null
	match state_name():
		&"Seated":
			text = _state.call(&"prompt")
		&"Climbing":
			text = _state.call(&"prompt")
		&"SlideRiding":
			pass
		_:
			_target = _find_target()
			if _target != null:
				text = String(_target.call(&"prompt"))
			elif state_name() == &"SurfaceSwimming" and find_ledge() != null:
				text = "Climb out"
			elif _leap_from_here():
				text = "Jump in"
	if _walk_up.is_valid() or (person != null and person.busy() and state_name() != &"Climbing"):
		text = ""
	if text != _prompt:
		_prompt = text
		prompt_changed.emit(text)

## Asked a few times a second at most: it feels all round for the bottom.
func _leap_from_here() -> bool:
	if Engine.get_physics_frames() % 6 == 0:
		_can_leap = find_leap() != null
	return _can_leap

## Whatever lies under the middle of the view if she can reach it, else what she is standing next to.
func _find_target() -> Node:
	if not first_person():
		var from: Vector3 = camera.global_position
		var ahead: Vector3 = -camera.global_basis.z
		var eye: Vector3 = global_position + Vector3.UP * _head_height
		# Nothing between her and the view counts.
		var skip: float = maxf((eye - from).dot(ahead) - 0.25, 0.0)
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from + ahead * skip, from + ahead * (skip + REACH + 0.6), 3, [get_rid()])
		q.collide_with_areas = true
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and (hit["position"] as Vector3).distance_to(eye) < REACH:
			var found: Node = _usable(hit["collider"])
			if found != null:
				return found
	var node: Node = _usable(_ray.get_collider()) if _ray.is_colliding() else null
	return node if node != null or first_person() else _beside()

func _usable(thing: Object) -> Node:
	var node: Node = thing as Node
	while node != null and not node.has_method(&"interact"):
		node = node.get_parent()
	return node if node != null and not String(node.call(&"prompt")).is_empty() else null

## The nearest usable thing close by that is roughly the way she faces or the way you look.
func _beside() -> Node:
	_probe.radius = 1.25
	var chest: Vector3 = global_position + Vector3.UP * 1.0
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis.IDENTITY, chest)
	q.collision_mask = 3
	q.collide_with_areas = true
	q.exclude = [get_rid()]
	var view: Vector3 = -global_basis.z
	var face: Vector3 = Basis(Vector3.UP, person.facing) * Vector3.FORWARD
	var best: Node = null
	var top: float = 0.62
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 24):
		var node: Node = _usable(hit["collider"])
		if node == null:
			continue
		var at: Vector3 = _touch_point(node)
		var way: Vector3 = Vector3(at.x - chest.x, 0.0, at.z - chest.z)
		if way.length() > 1.5:
			continue
		var score: float = maxf(face.dot(way.normalized()), view.dot(way.normalized())) - 0.12 * way.length()
		if score <= top:
			continue
		var wall: Dictionary = _raycast(global_position + Vector3.UP * 1.45, at)
		if not wall.is_empty() and _usable(wall["collider"]) != node and (wall["position"] as Vector3).distance_to(at) > 0.45:
			continue
		top = score
		best = node
	return best

## Where a hand goes to use something.
func _touch_point(node: Node) -> Vector3:
	if node.has_method(&"touch_point"):
		return node.call(&"touch_point", global_position)
	return (node as Node3D).global_position if node is Node3D else global_position

## False while she is still busy with the last thing.
func free_to_use() -> bool:
	return _use_in < 0.0 and not _walk_up.is_valid() and (person == null or not person.busy())

## Chooses what the next press of E is for, when a recorded walk is done again.
func aim_at(target: Node) -> void:
	_target = target

func _on_interact() -> void:
	if state_name() == &"Climbing":
		used.emit(null)
		_state.call(&"turn_round")
		return
	if not free_to_use():
		return
	used.emit(_target)
	if state_name() == &"Seated":
		if person != null:
			_state.call(&"use")
		else:
			_state.call(&"stand")
	elif _target != null:
		if person != null and _target.has_method(&"touch_kind") and is_grounded_state():
			# Her hand has to get there first.
			_using = _target
			var hand: Callable = _touch_point.bind(_using)
			if _using is Door:
				hand = (_using as Door).grip(global_position)
			_stand_off = float(STAND_OFF.get(_using.call(&"touch_kind"), 0.60))
			if _using is Door and (_using as Door).swings_at(global_position) == Vector3.ZERO:
				_stand_off = DOOR_AWAY
			_walk_up = hand
			_walk_left = 2.6
			_stall = 0.0
			_back_left = 0.0
			_show_use(hand.call() as Vector3, _using.call(&"touch_kind"))
		else:
			_target.call(&"interact", self)
	elif state_name() == &"SurfaceSwimming":
		try_climb_out()
	elif is_grounded_state():
		jump_in()

## How far back the view goes to show what she does with her hands, and how far round it tips, by what it is. A door is
## not among them: the way through it is where you are looking already.
const USE_VIEWS: Dictionary[StringName, Vector2] = {&"switch": Vector2(1.75, -0.16), &"leaves": Vector2(1.75, -0.18), &"poke": Vector2(2.1, -0.20), &"push": Vector2(2.9, -0.04)}

## A little to one side of her and in, to see past her shoulder what she is doing.
func _show_use(at: Vector3, kind: StringName) -> void:
	if not USE_VIEWS.has(kind) or person == null:
		return
	var how: Vector2 = USE_VIEWS[kind]
	var to: Vector3 = at - global_position
	# From where she will be standing.
	var stands: Vector3 = global_position + to * Vector3(1.0, 0.0, 1.0) * maxf(1.0 - _stand_off / maxf(Vector2(to.x, to.z).length(), 0.01), 0.0)
	var yaw: float = camera.clear_yaw(stands + Vector3.UP * 1.4, atan2(-to.x, -to.z), [0.7, -0.7, 0.95, -0.95, 0.45, -0.45, 1.25, -1.25], how.x, how.y, rotation.y)
	camera.director.show(Director.Shot.new(&"use", yaw, how.y).hold().from(how.x, 0.12 * signf(wrapf(yaw - atan2(-to.x, -to.z), -PI, PI))).at_pace(2.3, 1.5).for_only(2.9))

func _update_use(delta: float) -> void:
	_back_left = maxf(_back_left - delta, 0.0)
	if _walk_up.is_valid():
		_arrive(delta)
	if _use_in < 0.0:
		return
	_use_in -= delta
	if _use_in < 0.0 and is_instance_valid(_using):
		if _using is Door:
			_back = (_using as Door).swings_at(global_position)
			_back_left = 0.62 if _back != Vector3.ZERO else 0.0
		_using.call(&"interact", self)

## Walks the last step or two up to a thing, then puts out a hand.
func _arrive(delta: float) -> void:
	var leaps: bool = _leap_to.is_finite()
	if not (leaps or is_instance_valid(_using)) or not is_grounded_state():
		_walk_up = Callable()
		_leap_to = Vector3.INF
		return
	var to: Vector3 = ((_walk_up.call() as Vector3) - global_position) * Vector3(1.0, 0.0, 1.0)
	_walk_left -= delta
	# A table or a wall in the way is near enough: she leans over it.
	_stall = _stall + delta if Vector2(velocity.x, velocity.z).length() < 0.22 else 0.0
	if to.length() > _stand_off + 0.05 and _walk_left > 0.0 and _stall < 0.22:
		return
	var hand: Callable = _walk_up
	if leaps:
		# Turned to the water first.
		if absf(wrapf(atan2(-_leap_to.x, -_leap_to.z) - person.facing, -PI, PI)) > 0.5 and _walk_left > 0.0:
			return
		_walk_up = Callable()
		velocity = Vector3.ZERO
		person.gather(_leap_to)
		return
	_walk_up = Callable()
	if to.length() < 1.5:
		_use_in = person.reach(hand, _using.call(&"touch_kind"), float(_using.call(&"touch_time")) if _using.has_method(&"touch_time") else 0.35, _using.call(&"hold", global_position) if _using.has_method(&"hold") else {})
	else:
		_use_in = 0.0

## True while she moves away from something she is still facing.
func backing_off() -> bool:
	return _back_left > 0.0

# --- Footsteps -------------------------------------------------------------

func _update_steps(delta: float) -> void:
	if not is_grounded_state():
		return
	var speed: float = Vector2(velocity.x, velocity.z).length()
	_bob_phase += speed * delta * 4.2
	if person != null:
		return
	_stride += speed * delta
	if _stride > (1.15 if state_name() == &"Running" else 0.70):
		_stride = 0.0
		stepped.emit(surface_below(), state_name() == &"Running")

func _on_foot_down(where: Vector3, _left: bool, pace: float) -> void:
	if state_name() == &"Climbing":
		stepped.emit((_state as Climbing).underfoot(where), false)
	elif is_grounded_state() and pace > 0.3:
		stepped.emit(surface_below(), pace > 2.6)

## What the floor is made of under her, or somewhere near.
func surface_below(at: Vector3 = Vector3.INF) -> StringName:
	if feet_water_depth() > 0.05:
		return &"water"
	var from: Vector3 = (at if at.is_finite() else global_position) + Vector3.UP * 0.4
	var hit: Dictionary = _raycast(from, from + Vector3.DOWN * 1.0)
	if hit.is_empty():
		return &"stone"
	var body: Node = hit["collider"]
	var owner_node: Node = body
	while owner_node != null and owner_node != get_parent():
		if owner_node.has_method(&"surface_at"):
			return owner_node.call(&"surface_at", hit["position"])
		owner_node = owner_node.get_parent()
	return body.get_meta(&"surface", &"stone")
