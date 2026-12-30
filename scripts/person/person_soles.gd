class_name PersonSoles
extends RefCounted
## Her boots against the ground that is drawn. Each sole is felt at nine points, and whichever comes down first, heel, toe
## or the edge of a stone, is the one she stands on: nothing of a boot goes below what is under it, and nothing hovers.

## Points of the left boot on the resting figure. The first five go with the foot and the rest with the toes.
const POINTS: Array[Vector3] = [Vector3(0.178, 0.0, -0.014), Vector3(0.142, 0.0, 0.018), Vector3(0.219, 0.0, 0.024),
	Vector3(0.141, 0.002, 0.050), Vector3(0.219, 0.002, 0.050),
	Vector3(0.122, 0.0, 0.142), Vector3(0.231, 0.0, 0.142), Vector3(0.168, 0.0, 0.205), Vector3(0.165, 0.004, 0.220)]
const TOES_FROM: int = 5
## How far above a point the ground under it may be found, and how far below.
const ABOVE: float = 0.11
const BELOW: float = 0.20
## A rise across the boot of more than this is an edge and not a slope.
const EDGE: float = 0.055
## What is lower than this she can put a foot on, or half on.
const LEAST: float = 0.045
## Grass, soil and rugs give this much under a boot.
const GIVES: float = 0.004

var _body: PersonBody
var _from_foot: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _boot: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _boots: Array[Shape3D] = []
var _heights: PackedFloat32Array = PackedFloat32Array()

func _init(body: PersonBody) -> void:
	_body = body
	for k: int in 2:
		var s: String = "_" + String(PersonBody.SIDES[k])
		for i: int in POINTS.size():
			var on: Vector3 = body.rest[body.id[StringName(("foot" if i < TOES_FROM else "ball") + s)]]
			_from_foot[k].append(POINTS[i] * Vector3(1.0 if k == 0 else -1.0, 1.0, 1.0) - on)
	_heights.resize(POINTS.size())
	_ray.collision_mask = TouchWorld.LAYER
	_ray.hit_back_faces = true
	_boot.collision_mask = TouchWorld.LAYER
	# A boot from above the sole to the ankle, from the ball of the foot, level.
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		var ball: Vector3 = body.rest[body.id[StringName("ball_" + PersonBody.SIDES[k])]]
		var points: PackedVector3Array = PackedVector3Array()
		for i: int in [0, 1, 2, 5, 6, 7, 8]:
			for high: float in [LEAST, 0.055 if i >= TOES_FROM else 0.10]:
				points.append((POINTS[i] * Vector3(side, 0.0, 1.0) - ball * Vector3(1.0, 0.0, 1.0)) * 0.97 + Vector3.UP * high)
		var boot: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		boot.points = points
		boot.margin = 0.002
		_boots.append(boot)

## Where the points of a boot are, for an ankle here turned like this and toes bent up by some angle.
func points(k: int, ankle: Vector3, turned: Quaternion, toes: float) -> PackedVector3Array:
	var s: String = "_" + String(PersonBody.SIDES[k])
	var ball: Vector3 = ankle + turned * (_body.rest[_body.id[StringName("ball" + s)]] - _body.rest[_body.id[StringName("foot" + s)]])
	var bent: Quaternion = turned * Quaternion(Vector3.RIGHT, -toes)
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in POINTS.size():
		out.append(ankle + turned * _from_foot[k][i] if i < TOES_FROM else ball + bent * _from_foot[k][i])
	return out

## What is drawn under a point of the world, or -INF.
func under(at: Vector3, above: float = ABOVE, below: float = BELOW) -> float:
	var hit: Dictionary = _under(at, above, below)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF

func _under(at: Vector3, above: float, below: float) -> Dictionary:
	_ray.from = at + Vector3.UP * above
	_ray.to = at + Vector3.DOWN * below
	return _body.skeleton.get_world_3d().direct_space_state.intersect_ray(_ray)

## How far a boot has to go up so that no part of it is below the ground, or down (less than 0) until it touches.
## INF if there is nothing under it. figure: from figure space to the world.
func off_ground(figure: Transform3D, at: PackedVector3Array) -> float:
	var most: float = -INF
	for i: int in at.size():
		var p: Vector3 = figure * at[i]
		var hit: Dictionary = _under(p, ABOVE, BELOW)
		if hit.is_empty() or (hit["normal"] as Vector3).y < 0.25:
			continue
		var y: float = (hit["position"] as Vector3).y
		if TouchWorld.current.is_soft(hit["rid"]):
			y -= GIVES
		most = maxf(most, y - p.y)
	return most if is_finite(most) else INF

## How the ground lies under a boot that is flat on it: laid across whatever high points there are. at: the ball of the
## foot in the world.
func lie(k: int, at: Vector3, yaw: float) -> Quaternion:
	var turned: Basis = Basis(Vector3.UP, yaw)
	var ball: Vector3 = _body.rest[_body.id[StringName("ball_" + PersonBody.SIDES[k])]]
	var side: float = 1.0 if k == 0 else -1.0
	var from: Array[Vector3] = []
	for i: int in [0, 5, 6, 7]:
		var p: Vector3 = at + turned * ((POINTS[i] * Vector3(side, 1.0, 1.0) - ball) * Vector3(1.0, 0.0, 1.0))
		var y: float = under(p)
		if not is_finite(y) or absf(y - at.y) > EDGE:
			return Quaternion.IDENTITY
		p.y = y
		from.append(p)
	var along: Vector3 = (from[1] + from[2]) * 0.5 - from[0]
	var across: Vector3 = (from[1] - from[2]) * side
	# If the toe is higher still, the boot lies on heel and toe.
	var to_toe: Vector3 = from[3] - from[0]
	if to_toe.y / to_toe.length() > along.y / along.length():
		along = to_toe
	var up: Vector3 = across.cross(along).normalized()
	if up.y < 0.0:
		up = -up
	return Quaternion(Vector3.UP, up) if up.y > 0.8 else Quaternion.IDENTITY

## How far a boot must keep to the side, level, so as not to stand in the leg of a chair or go through a wall. ball: where
## it would be, on the ground. from: a place at its own height that is clear, under the middle of her.
func aside(k: int, ball: Vector3, yaw: float, from: Vector3) -> Vector3:
	var turned: Basis = Basis(Vector3.UP, yaw)
	var side: float = 1.0 if k == 0 else -1.0
	var middle: Vector3 = turned * Vector3(side * 0.004, 0.0, -0.055)
	var ahead: Vector3 = turned * Vector3(side * 0.004, 0.0, 0.066)
	var space: PhysicsDirectSpaceState3D = _body.skeleton.get_world_3d().direct_space_state
	var by: Vector3 = Vector3.ZERO
	var high: Vector3 = Vector3.UP * 0.075
	_boot.shape = _boots[k]
	# Past a face of something as seen from where she stands: back to this side of it.
	for reach: Vector3 in [ahead, middle]:
		_ray.from = Vector3(from.x, ball.y, from.z) + high
		_ray.to = ball + reach + by + high
		var hit: Dictionary = space.intersect_ray(_ray)
		if not hit.is_empty() and absf((hit["normal"] as Vector3).y) < 0.5:
			var n: Vector3 = ((hit["normal"] as Vector3) * Vector3(1.0, 0.0, 1.0)).normalized()
			var past: float = 0.05 - (_ray.to - (hit["position"] as Vector3)).dot(n)
			by += n * clampf(past, 0.0, 0.30)
	for i: int in 3:
		_boot.transform = Transform3D(turned, ball + by)
		var met: PackedVector3Array = space.collide_shape(_boot, 16)
		var most: Vector3 = Vector3.ZERO
		for j: int in range(0, met.size(), 2):
			var out: Vector3 = (met[j + 1] - met[j]) * Vector3(1.0, 0.0, 1.0)
			if out.length_squared() > most.length_squared():
				most = out
		if most.length_squared() < 1e-7:
			break
		by += most * 1.02
	return by.limit_length(0.30)
