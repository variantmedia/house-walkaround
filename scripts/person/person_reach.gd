class_name PersonReach
extends RefCounted
## Her hands go out to meet things before they are run into. Walking along a table, a counter or the back of a sofa she
## lets a hand slide over it; along a wall her fingertips; and when she walks up against something and keeps on, both her
## palms go up to it. What is there is felt on the house as it is drawn, right where the hand will be, each frame. Then
## PersonTouch lays each finger on it.

## How high something may be for a hand to slide along the top of it.
const LOW: float = 0.66
const HIGH: float = 1.10
## How far out from the middle of her a hand looks for it, near to far.
const OUT: Array[float] = [0.31, 0.38, 0.45, 0.52]
const WALL_OUT: float = 0.56
const WALL_HIGH: float = 1.04
## She does this strolling, not standing or running.
const SLOW: float = 0.35
const FAST: float = 2.3
## How often she touches what she could.
const TOPS: float = 0.75
const WALLS: float = 0.40
## From her wrist down to what her palm slides on, and from her wrist to her fingertips.
const PALM: float = 0.036
const WRIST_OFF: float = 0.052
## The same with her palm flat against something.
const PRESSED: float = 0.026

## Round where her palm lies, what else must be free, and how level it has to be.
const ROOM: Array[Vector3] = [Vector3(0.0, 0.0, 0.10), Vector3(0.05, 0.0, 0.04), Vector3(-0.05, 0.0, 0.04)]
const LEVEL: float = 0.012

enum On { NOTHING, TOP, WALL, AHEAD }

class Hand:
	var on: On = On.NOTHING
	## How far out it has come, 0 to 1, and how far from the middle of her it slides.
	var in_: float = 0.0
	var out: float = 0.40
	## Where it lies and which way that faces, in figure space.
	var at: Vector3 = Vector3.ZERO
	var up: Vector3 = Vector3.UP
	## Something here that she has decided to leave alone, until there has been nothing for a while.
	var lets_be: float = 0.0
	var gone: float = 0.0

var hands: Array[Hand] = [Hand.new(), Hand.new()]
## Lets a test have her touch everything, or nothing.
var always: bool = false

var _body: PersonBody
var _touch: PersonTouch
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _space: PhysicsDirectSpaceState3D
var _figure: Transform3D
var _stuck: float = 0.0
var _turn: int = 0

func _init(body: PersonBody, touch: PersonTouch) -> void:
	_body = body
	_touch = touch
	_rng.seed = 40
	_ray.collision_mask = TouchWorld.LAYER
	_ray.hit_back_faces = true

## moving: her own movement, level; wish: where she is being walked, or zero; free: which hands have nothing to do.
func update(figure: Transform3D, moving: Vector3, wish: Vector3, free: Array[bool], delta: float) -> void:
	if TouchWorld.current == null:
		return
	_figure = figure
	_space = _body.skeleton.get_world_3d().direct_space_state
	var speed: float = moving.length()
	# Walking on and getting nowhere.
	var against: bool = wish.length() > 0.4 and speed < 0.35 and (figure.basis.inverse() * wish.normalized()).z > 0.75
	_stuck = _stuck + delta if against else maxf(_stuck - delta * 3.0, 0.0)
	_stuck = minf(_stuck, 0.6)
	_turn = 1 - _turn
	for k: int in 2:
		_hand(k, free[k], speed, delta)

func _hand(k: int, free: bool, speed: float, delta: float) -> void:
	var h: Hand = hands[k]
	var found: bool = false
	if free:
		if h.on != On.NOTHING:
			found = _still(k, h, speed, delta)
		elif _stuck > 0.25:
			found = _ahead(k, h)
			if found:
				h.on = On.AHEAD
		elif _turn == k and speed > SLOW and speed < FAST and h.in_ <= 0.0:
			var there: On = _look(k, h)
			if there == On.NOTHING:
				h.gone += delta * 2.0
				if h.gone > 0.5:
					h.lets_be = 0.0
			else:
				h.gone = 0.0
				if h.lets_be <= 0.0:
					found = always or _rng.randf() < (TOPS if there == On.TOP else WALLS)
					h.on = there if found else On.NOTHING
					h.lets_be = 0.0 if found else 1.0
	if found:
		h.in_ = move_toward(h.in_, 1.0, delta * (3.4 if h.on != On.AHEAD else 5.0))
	else:
		h.in_ = move_toward(h.in_, 0.0, delta * 2.8)
		if h.in_ <= 0.0:
			h.on = On.NOTHING
	var w: float = smoothstep(0.0, 1.0, h.in_)
	_touch.lays[k] = w if h.in_ > 0.0 else 0.0
	if h.in_ > 0.0:
		_lay(k, h, w)

## What there is beside her to touch, that goes on for a bit.
func _look(k: int, h: Hand) -> On:
	var side: float = 1.0 if k == 0 else -1.0
	for out: float in OUT:
		var here: Vector3 = _top(side * out, 0.16)
		if not here.is_finite():
			continue
		var on: Vector3 = _top(side * out, 0.42)
		if on.is_finite() and absf(on.y - here.y) < 0.03:
			h.out = out + 0.02
			h.at = here
			h.up = Vector3.UP
			return On.TOP
		return On.NOTHING
	var wall: Dictionary = _wall(side, 0.16)
	if not wall.is_empty():
		var on: Dictionary = _wall(side, 0.46)
		if not on.is_empty() and absf((on["at"] as Vector3).x - (wall["at"] as Vector3).x) < 0.09:
			h.at = wall["at"]
			h.up = wall["up"]
			return On.WALL
	return On.NOTHING

## Whether it is still there, where her hand is now.
func _still(k: int, h: Hand, speed: float, delta: float) -> bool:
	var side: float = 1.0 if k == 0 else -1.0
	match h.on:
		On.TOP:
			if speed < 0.12 or speed > FAST * 1.15:
				return false
			var here: Vector3 = _top(side * h.out, 0.16)
			if not here.is_finite():
				# The edge comes nearer or goes away from her: she follows it a little.
				for by: float in [0.05, -0.05]:
					here = _top(side * clampf(h.out + by, 0.29, 0.54), 0.16)
					if here.is_finite():
						h.out = clampf(h.out + by * minf(delta * 12.0, 1.0), 0.29, 0.54)
						here.x = side * h.out
						break
			if not here.is_finite() or absf(here.y - h.at.y) > LEVEL:
				return false
			# Something stands in her hand's way: she lifts it before it gets there.
			var on: Vector3 = here + Vector3(0.0, 0.0, 0.12 + speed * 0.30)
			var way: Dictionary = _feel(here + Vector3(0.0, 0.025, 0.05), on + Vector3(0.0, 0.025, 0.0))
			if not way.is_empty() or _taken(_figure * on):
				return false
			h.at = here
			return true
		On.WALL:
			if speed < 0.12 or speed > FAST * 1.15:
				return false
			var wall: Dictionary = _wall(side, 0.16)
			if wall.is_empty() or absf((wall["at"] as Vector3).x - h.at.x) > 0.10:
				return false
			h.at = wall["at"]
			h.up = h.up.slerp(wall["up"], 1.0 - exp(-14.0 * delta)).normalized()
			return true
		On.AHEAD:
			return _stuck > 0.1 and _ahead(k, h)
	return false

func _ahead(k: int, h: Hand) -> bool:
	var side: float = 1.0 if k == 0 else -1.0
	var hit: Dictionary = _feel(Vector3(side * 0.19, 1.20, 0.05), Vector3(side * 0.19, 1.20, 0.60))
	if hit.is_empty() or (hit["up"] as Vector3).z > -0.6:
		return false
	h.at = hit["at"]
	h.up = hit["up"]
	return true

func _top(x: float, z: float) -> Vector3:
	# Nothing is in between, so that she doesn't reach through a railing.
	var from: Vector3 = Vector3(x * 0.55, HIGH + 0.08, z)
	var over: Vector3 = Vector3(x, HIGH + 0.06, z)
	if not _feel(from, over).is_empty():
		return Vector3.INF
	var hit: Dictionary = _feel(over, Vector3(x, LOW, z))
	if hit.is_empty() or (hit["up"] as Vector3).y < 0.94 or _taken(_figure * (hit["at"] as Vector3)):
		return Vector3.INF
	# And room for her forearm behind her hand: no kettle, no shelf over it.
	var at: Vector3 = hit["at"]
	var elbow: Vector3 = Vector3(signf(x) * 0.30, maxf(at.y + 0.10, 1.06), z - 0.24)
	if not _feel(elbow, at + Vector3(0.0, 0.06, 0.0)).is_empty() or not _feel(elbow + Vector3(0.0, 0.05, 0.0), at + Vector3(0.0, 0.13, 0.05)).is_empty():
		return Vector3.INF
	return at if _clear(at) else Vector3.INF

## Whether there is a hand's room there: level where her fingers go, and nothing standing beside her palm.
func _clear(at: Vector3) -> bool:
	for by: Vector3 in ROOM:
		var hit: Dictionary = _feel(at + by + Vector3.UP * 0.12, at + by + Vector3.DOWN * LEVEL)
		if hit.is_empty():
			if by.z > 0.0:
				return false
		elif (hit["at"] as Vector3).y > at.y + LEVEL:
			return false
	return true

## Whether a cup or a book is there, that her hand would go through.
func _taken(at: Vector3) -> bool:
	if Things.current == null:
		return false
	for t: Thing in Things.current.all:
		if t.global_position.distance_squared_to(at) < 0.05:
			return true
	return false

func _wall(side: float, z: float) -> Dictionary:
	var hit: Dictionary = _feel(Vector3(side * 0.12, WALL_HIGH, z), Vector3(side * WALL_OUT, WALL_HIGH, z))
	if hit.is_empty() or absf((hit["up"] as Vector3).y) > 0.35 or absf((hit["up"] as Vector3).x) < 0.7 or absf((hit["at"] as Vector3).x) < 0.24:
		return {}
	return hit

func _feel(from: Vector3, to: Vector3) -> Dictionary:
	_ray.from = _figure * from
	_ray.to = _figure * to
	var hit: Dictionary = _space.intersect_ray(_ray)
	if hit.is_empty():
		return hit
	return {"at": _figure.affine_inverse() * (hit["position"] as Vector3), "up": _figure.basis.inverse() * (hit["normal"] as Vector3)}

func _lay(k: int, h: Hand, w: float) -> void:
	var side: float = 1.0 if k == 0 else -1.0
	var from: Vector3 = _body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
	var fingers: Vector3
	var palm: Vector3 = -h.up
	var wrist: Vector3
	var elbow: Vector3 = Vector3(side * 0.55, -0.45, -0.75)
	match h.on:
		On.TOP:
			# Her wrist is a little higher than her fingers, and trails behind them.
			fingers = Vector3(side * 0.34, -0.20, 0.90).normalized()
			wrist = h.at + Vector3(-side * 0.02, PALM + 0.012, -0.09)
		On.WALL:
			# The tips of her fingers, her palm off it.
			fingers = (Vector3(0.0, 0.42, 0.85) - h.up * 0.30).normalized()
			wrist = h.at + h.up * WRIST_OFF - Vector3(0.0, 0.06, 0.10)
			palm = (-h.up + Vector3(0.0, -0.1, -0.2)).normalized()
		_:
			# Flat on it, the heel of her hand too.
			fingers = Vector3(side * 0.10, 0.95, 0.0).normalized()
			wrist = h.at + h.up * PRESSED - Vector3(0.0, 0.07, 0.0)
			elbow = Vector3(side * 0.60, -0.80, -0.10)
	# No further than her arm goes without leaning.
	wrist = from + (wrist - from).limit_length(_body.arm_length * 0.97)
	# Up her side first, her fingers still down, and then out over the edge; or toward the wall.
	var hangs: Vector3 = _body.hand_of(k)
	var way: Vector3
	var turned: float = w
	if h.on == On.TOP:
		var over: Vector3 = Vector3(side * 0.20, wrist.y + 0.13, minf(wrist.z, 0.04))
		# In toward her first, so that it comes up on her side of the edge.
		hangs.x = lerpf(hangs.x, side * minf(absf(hangs.x), 0.20), smoothstep(0.0, 0.2, w))
		way = hangs.lerp(over, smoothstep(0.0, 0.6, w)).lerp(wrist, smoothstep(0.45, 1.0, w))
		turned = smoothstep(0.35, 0.8, w)
	else:
		way = hangs.lerp(wrist, w) + h.up * 0.08 * sin(PI * w)
	_body.reach_hand(k, way, elbow, smoothstep(0.0, 0.25, w), 0.5)
	_body.aim_hand(k, fingers, palm, turned)
	_body.curl[k] = lerpf(_body.curl[k], 0.14 if h.on != On.WALL else 0.24, w)
	_body.splay[k] = lerpf(_body.splay[k], 0.30, w)
	_body.thumb[k] = lerpf(_body.thumb[k], 0.12, w)
