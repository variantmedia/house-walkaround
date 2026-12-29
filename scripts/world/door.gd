class_name Door
extends AnimatableBody3D
## A hinged door. The origin is on the hinge line.

signal moved(open: bool)

@export var open_angle: float = 1.65
@export var is_open: bool = false

var _tween: Tween
var _closed_yaw: float = 0.0

@onready var _sound: AudioStreamPlayer3D = get_node_or_null(^"Sound")

func _ready() -> void:
	add_to_group(&"doors")
	_closed_yaw = rotation.y
	if is_open:
		rotation.y += open_angle

func prompt() -> String:
	return "Close door" if is_open else "Open door"

func touch_kind() -> StringName:
	return &"door"

## Her hand goes with the door for the first part of its swing.
func touch_time() -> float:
	return 0.42

func touch_point(from: Vector3) -> Vector3:
	return (grip(from) as Callable).call()

## Its knob on the side she stands on, as Contacts.hold_on gives it.
func hold(from: Vector3) -> Dictionary:
	return Contacts.hold_on(self, from)

## The knob, on the side she stands on: a function, because the door moves.
func grip(from: Vector3) -> Callable:
	var knob: Dictionary = hold(from)
	if not knob.is_empty():
		return func() -> Vector3: return Contacts.middle_of(knob)
	var side: float = signf((global_transform.affine_inverse() * from).z)
	var shape: CollisionShape3D = find_children("*", "CollisionShape3D", false, false)[0] if not find_children("*", "CollisionShape3D", false, false).is_empty() else null
	var width: float = shape.position.x * 2.0 if shape != null else 0.9
	return func() -> Vector3: return global_transform * Vector3(width * 0.90, 1.0, side * 0.055)

## Which way someone standing there should step if it is about to open toward them, or nowhere.
func swings_at(from: Vector3) -> Vector3:
	var local: Vector3 = global_transform.affine_inverse() * from
	if is_open or signf(local.z) == signf(open_angle) or absf(local.z) > 1.3:
		return Vector3.ZERO
	return (global_basis * Vector3(0.25, 0.0, signf(local.z))).normalized()

## How far open it is just now, 0 to 1.
func opened() -> float:
	return clampf((rotation.y - _closed_yaw) / open_angle, 0.0, 1.0)

## The way through the doorway from the side someone stands on, level, or nowhere if they are not in front of it.
func way_through(from: Vector3) -> Vector3:
	var frame: Transform3D = global_transform * Transform3D(Basis(Vector3.UP, _closed_yaw - rotation.y), Vector3.ZERO)
	var local: Vector3 = frame.affine_inverse() * from
	if absf(local.z) > 1.3 or local.x < -0.4 or local.x > 1.6:
		return Vector3.ZERO
	return (frame.basis * Vector3(0.0, 0.0, -signf(local.z))).normalized()

## Shut at once and without a sound, for tools that measure the house.
func shut() -> void:
	put(false)

## Open or shut at once and without a sound.
func put(open: bool) -> void:
	if _tween != null:
		_tween.kill()
	rotation.y = _closed_yaw + (open_angle if open else 0.0)
	is_open = open

## True while it swings.
func is_moving() -> bool:
	return _tween != null and _tween.is_running()

func interact(_player: Player) -> void:
	is_open = not is_open
	moved.emit(is_open)
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(self, ^"rotation:y", _closed_yaw + (open_angle if is_open else 0.0), 0.9) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if _sound != null:
		_sound.play()
