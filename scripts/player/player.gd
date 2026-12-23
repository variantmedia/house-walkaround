class_name Player
extends CharacterBody3D
## First-person body. Movement lives in the child states; this holds the shared
## physics helpers, water queries, camera smoothing and interaction.

signal state_changed(state: StringName)
signal jumped
signal landed(speed: float)
signal splashed(strength: float)
signal surfaced
signal submerged_changed(under: bool)
signal slide_started
signal slide_ended
signal prompt_changed(text: String)
signal stepped(surface: StringName, running: bool)

const EYE_HEIGHT: float = 1.62
const CROUCH_EYE: float = 1.05
const SEATED_EYE: float = 0.72
const FLOAT_EYE_CLEARANCE: float = 0.16
const SWIM_ENTER_DEPTH: float = 1.28
const SWIM_EXIT_DEPTH: float = 1.12
const STEP_HEIGHT: float = 0.34
const STAND_HEIGHT: float = 1.72
const RADIUS: float = 0.26

@export var walk_speed: float = 2.6
@export var run_speed: float = 5.2
@export var swim_speed: float = 1.7
@export var dive_speed: float = 2.1
@export var jump_velocity: float = 4.1
@export var gravity: float = 11.5
@export var ground_accel: float = 14.0
@export var air_accel: float = 2.6
@export var swim_accel: float = 2.4

var pitch: float = 0.0
var camera_roll_target: float = 0.0
var head_height_target: float = EYE_HEIGHT
var crouching: bool = false
var water: WaterVolume
var spawn_transform: Transform3D

var _state: PlayerState
var _head_height: float = EYE_HEIGHT
var _smooth_offset: float = 0.0
var _roll: float = 0.0
var _bob_phase: float = 0.0
var _stride: float = 0.0
var _prompt: String = ""
var _target: Node
var _air_speed: float = 2.6

@onready var _shape: CollisionShape3D = $Shape
@onready var _body_shape: CylinderShape3D = _shape.shape
@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera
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

func _physics_process(delta: float) -> void:
	refresh_water()
	_update_crouch()
	_state.physics_update(delta)
	_update_steps(delta)
	_update_target()
	if global_position.y < -14.0:
		reset_to_spawn()

func _process(delta: float) -> void:
	_state.apply_look(InputRouter.consume_look())
	_head_height = lerpf(_head_height, head_height_target, 1.0 - exp(-9.0 * delta))
	_smooth_offset = lerpf(_smooth_offset, 0.0, 1.0 - exp(-13.0 * delta))
	_roll = lerpf(_roll, camera_roll_target, 1.0 - exp(-5.0 * delta))
	var bob: Vector2 = Vector2.ZERO
	if Settings.head_bob and is_grounded_state():
		var amount: float = clampf(Vector2(velocity.x, velocity.z).length() / run_speed, 0.0, 1.0)
		bob = Vector2(cos(_bob_phase * 0.5) * 0.012, sin(_bob_phase) * 0.022) * amount
	head.position = Vector3(bob.x, _head_height + _smooth_offset + bob.y, 0.0)
	head.rotation = Vector3(pitch, 0.0, _roll)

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

func reset_to_spawn() -> void:
	velocity = Vector3.ZERO
	if state_name() != &"Walking":
		change_state(&"Walking")
	global_transform = spawn_transform
	pitch = 0.0
	reset_physics_interpolation()

func teleport(position_: Vector3, yaw: float, pitch_: float = 0.0) -> void:
	velocity = Vector3.ZERO
	if state_name() != &"Walking":
		change_state(&"Walking")
	global_position = position_
	rotation.y = yaw
	pitch = pitch_
	reset_physics_interpolation()

# --- Movement helpers ------------------------------------------------------

func wish_direction() -> Vector3:
	var i: Vector2 = InputRouter.move_vector()
	return (global_basis.x * i.x - global_basis.z * i.y).limit_length(1.0)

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
	var before: Vector3 = global_position
	var flat: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var motion: Vector3 = flat * delta
	var vertical: float = velocity.y
	move_and_slide()
	if not grounded or flat.length() < 0.1 or vertical > 0.5:
		return
	var moved: Vector3 = global_position - before
	if Vector2(moved.x, moved.z).length() > motion.length() * 0.75:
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
	_smooth_offset = clampf(global_position.y + head.position.y - eye.y, -1.2, 1.2)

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

func _standing_blocked(at: Transform3D) -> bool:
	var probe: CapsuleShape3D = CapsuleShape3D.new()
	probe.radius = RADIUS - 0.03
	probe.height = STAND_HEIGHT - 0.1
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = probe
	q.collision_mask = 1
	q.exclude = [get_rid()]
	q.transform = at.translated(Vector3.UP * (STAND_HEIGHT * 0.5 + 0.06))
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func try_climb_out() -> bool:
	var spot: Variant = find_ledge()
	if spot == null:
		return false
	var place: Vector3 = spot
	hide_height_change(place + Vector3.UP * EYE_HEIGHT)
	global_position = place
	velocity = Vector3.ZERO
	splashed.emit(0.25)
	change_state(&"Walking")
	return true

# --- Interaction -----------------------------------------------------------

func _update_target() -> void:
	var text: String = ""
	_target = null
	match state_name():
		&"Seated":
			text = "Stand up"
		&"SlideRiding":
			pass
		_:
			var node: Node = _ray.get_collider() as Node if _ray.is_colliding() else null
			while node != null and not node.has_method(&"interact"):
				node = node.get_parent()
			if node != null:
				_target = node
				text = String(node.call(&"prompt"))
			elif state_name() == &"SurfaceSwimming" and find_ledge() != null:
				text = "Climb out"
	if text != _prompt:
		_prompt = text
		prompt_changed.emit(text)

func _on_interact() -> void:
	if state_name() == &"Seated":
		_state.call(&"stand")
	elif _target != null:
		_target.call(&"interact", self)
	elif state_name() == &"SurfaceSwimming":
		try_climb_out()

# --- Footsteps -------------------------------------------------------------

func _update_steps(delta: float) -> void:
	if not is_grounded_state():
		return
	var speed: float = Vector2(velocity.x, velocity.z).length()
	_bob_phase += speed * delta * 4.2
	_stride += speed * delta
	var stride_length: float = 1.15 if state_name() == &"Running" else 0.78
	if _stride > stride_length:
		_stride = 0.0
		stepped.emit(surface_below(), state_name() == &"Running")

func surface_below() -> StringName:
	if feet_water_depth() > 0.05:
		return &"water"
	var from: Vector3 = global_position + Vector3.UP * 0.4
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
