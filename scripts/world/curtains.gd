class_name Curtains
extends Node
## Hangs each curtain on two small springs, one for the cloth above its tieback and one for the tail below.
## What moves them is air: the wake she drags along as she passes, and the breeze when a door near by is open.
## The material only hears about it while something is moving.

## The middle of each panel at the height of the tail, in the world.
@export var panels: PackedVector3Array = PackedVector3Array()
@export var material: ShaderMaterial
## Into the room from the window.
@export var room: Vector3 = Vector3.FORWARD

## How far to the side of her the air still moves, and how long it goes on after she has gone.
const WAKE: float = 0.62
const LINGERS: float = 0.55
const TAIL: float = 4.1        # swings to and fro, in radians a second
const BELLY: float = 6.5
const LOSS: float = 0.17
const DRAG: float = 1.5
## Cloth can't go through the wall behind it.
const WALL: float = 0.030
const MOST: float = 0.30
const REACH_OF_DOOR: float = 3.6

## Level offsets of each panel's tail and belly, and how fast they go.
var tail: PackedVector2Array = PackedVector2Array()
var belly: PackedVector2Array = PackedVector2Array()
## The air at each panel, in m/s.
var air: PackedVector2Array = PackedVector2Array()
var _tail_speed: PackedVector2Array = PackedVector2Array()
var _belly_speed: PackedVector2Array = PackedVector2Array()
var _player: Player
var _doors: Array[Door] = []
var _open: Dictionary[Door, float] = {}
var _last: Vector3 = Vector3.INF
var _told: PackedVector4Array = PackedVector4Array()

func _ready() -> void:
	add_to_group(&"curtains")
	tail.resize(panels.size())
	belly.resize(panels.size())
	air.resize(panels.size())
	_tail_speed.resize(panels.size())
	_belly_speed.resize(panels.size())
	_told.resize(panels.size())
	material.set_shader_parameter(&"panel", panels)
	material.set_shader_parameter(&"sway", _told)
	_find.call_deferred()

func _find() -> void:
	_player = get_tree().get_first_node_in_group(&"player") as Player
	for n: Node in get_tree().get_nodes_in_group(&"doors"):
		var d: Door = n as Door
		for p: Vector3 in panels:
			if d.global_position.distance_to(p) < REACH_OF_DOOR and not _doors.has(d):
				_doors.append(d)

func _process(delta: float) -> void:
	if _player == null or delta <= 0.0:
		return
	var her: Vector3 = _player.person.position_now() if _player.person != null else _player.global_position
	var going: Vector3 = (her - _last) / delta if _last.is_finite() else Vector3.ZERO
	_last = her
	# Set down somewhere else, not walked.
	if going.length() > 12.0:
		going = Vector3.ZERO
	for d: Door in _doors:
		_open[d] = move_toward(_open.get(d, 0.0), 1.0 if d.is_open else 0.0, delta * 0.9)
	step(her, Vector2(going.x, going.z), minf(delta, 0.05))
	_tell()

## her: where she stands. going: how fast, level.
func step(her: Vector3, going: Vector2, delta: float) -> void:
	for i: int in panels.size():
		var off: Vector2 = Vector2(panels[i].x - her.x, panels[i].z - her.z)
		var push: Vector2 = Vector2.ZERO
		if absf(panels[i].y - her.y - 0.6) < 1.4 and going.length() > 0.05:
			var near: float = exp(-pow(maxf(off.length() - 0.25, 0.0) / WAKE, 2.0))
			# Air is dragged along with her, and shouldered aside in front of her.
			push = (going * 0.62 + off.normalized() * maxf(going.dot(off.normalized()), 0.0) * 0.5) * near
		# The wake arrives at once and dies away.
		air[i] = push if push.length() > air[i].length() else air[i].lerp(push, 1.0 - exp(-delta / LINGERS))
		var wind: Vector2 = air[i] + _draught(panels[i])
		_swing(tail, _tail_speed, i, TAIL, wind, delta)
		_swing(belly, _belly_speed, i, BELLY, wind * 0.6, delta)

## The breeze that comes in at the doors near a panel.
func _draught(at: Vector3) -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	if Breeze.current == null:
		return sum
	for d: Door in _doors:
		var o: float = _open.get(d, 0.0)
		if o > 0.01:
			# It blows in, whichever way it blows outside, and spreads along the wall.
			var strong: float = Breeze.current.at(d.global_position).length() * o * exp(-Vector2(at.x - d.global_position.x, at.z - d.global_position.z).length() / 2.2)
			sum += (Vector2(room.x, room.z) * 2.6 + Vector2(signf(at.x - d.global_position.x), 0.0) * 1.1) * strong
	return sum

func _swing(at: PackedVector2Array, speed: PackedVector2Array, i: int, rate: float, wind: Vector2, delta: float) -> void:
	var x: Vector2 = at[i]
	var v: Vector2 = speed[i]
	v += (-x * rate * rate - v * 2.0 * LOSS * rate + (wind - v) * DRAG) * delta
	x += v * delta
	var out: float = x.dot(Vector2(room.x, room.z))
	if out < -WALL:
		x -= Vector2(room.x, room.z) * (out + WALL)
		v -= Vector2(room.x, room.z) * minf(v.dot(Vector2(room.x, room.z)), 0.0) * 1.3
	at[i] = x.limit_length(MOST)
	speed[i] = v

func _tell() -> void:
	var now: PackedVector4Array = PackedVector4Array()
	var moved: bool = false
	for i: int in panels.size():
		now.append(Vector4(tail[i].x, tail[i].y, belly[i].x, belly[i].y))
		moved = moved or now[i].distance_to(_told[i]) > 0.0003
	if moved:
		_told = now
		material.set_shader_parameter(&"sway", now)
