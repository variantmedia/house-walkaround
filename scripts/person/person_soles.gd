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
	_shin.radius = 0.060
	_shin.height = 0.36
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
## it would be, on the ground. from: a place at its own height that is clear, under the middle of her. shin: her leg above it
## has to have room too, as it will when she stands on that foot.
func aside(k: int, ball: Vector3, yaw: float, from: Vector3, shin: bool = false) -> Vector3:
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
	for i: int in (6 if shin else 3):
		_boot.shape = _boots[k]
		_boot.transform = Transform3D(turned, ball + by)
		if i % 2 == 1 and shin:
			_boot.shape = _shin
			_boot.transform = _shin_at(k, ball + by, turned, ball + by + turned * Vector3(0.0, 1.0, -0.11))
		var met: PackedVector3Array = space.collide_shape(_boot, 16)
		var most: Vector3 = Vector3.ZERO
		for j: int in range(0, met.size(), 2):
			var out: Vector3 = (met[j + 1] - met[j]) * Vector3(1.0, 0.0, 1.0)
			if out.length_squared() > most.length_squared():
				most = out
		if most.length_squared() < 1e-7:
			if shin and i % 2 == 0:
				continue
			break
		by += most * 1.02
	return by.limit_length(0.30)

## The places near where a foot would stand that it might stand instead, nearest first: how far across her, how far
## ahead, and how much further out it turns.
static var _tries: Array[Vector3] = []

## Where to stand a foot on stairs and among things: somewhere the whole boot is on one level, with nothing in it and
## nothing in the shin above it, as near as can be to where it would be. She sets it across the tread if that is what it
## takes. hip, ahead: where that leg comes from, and which way its knee points. other: where her other foot stands, or INF.
## Returns how far aside it goes, how much further out it turns, and how badly it stands even so: 0 if nothing is in its way.
func stand(k: int, ball: Vector3, yaw: float, from: Vector3, other: Vector3, other_yaw: float, hip: Vector3, ahead: Vector3) -> Array:
	# On two stairs at once her hips are only as high as the lower foot lets them be, and the other knee bends.
	if other.is_finite():
		hip.y = minf(hip.y, other.y + _body.ankle_height + _body.leg_length * 0.985)
	var plain: Vector3 = aside(k, ball, yaw, from)
	if _stands(k, ball + plain, yaw, from.y, hip, ahead) <= 0.0:
		return [plain, 0.0, 0.0]
	if _tries.is_empty():
		for turn: float in [0.0, 0.25, 0.5, 0.8, 1.1, -0.2]:
			for x: int in range(-4, 5):
				for z: int in range(-4, 5):
					if x * x + z * z <= 17:
						_tries.append(Vector3(x * 0.05, z * 0.05, turn))
		_tries.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _far(a) < _far(b))
	var side: float = 1.0 if k == 0 else -1.0
	var hers: Basis = Basis(Vector3.UP, yaw)
	var best: Array = [plain, 0.0, _stands(k, ball + plain, yaw, from.y, hip, ahead)]
	var least: float = float(best[2]) + plain.length()
	for one: Vector3 in _tries:
		if _far(one) >= least:
			break
		var by: Vector3 = hers * Vector3(one.x * side, 0.0, one.y)
		var turned: float = yaw + one.z * side
		if other.is_finite() and _near_other(ball + by, turned, other, other_yaw):
			continue
		if _behind(from, ball + by):
			continue
		var bad: float = _stands(k, ball + by, turned, from.y, hip, ahead)
		if bad + _far(one) < least:
			least = bad + _far(one)
			best = [by, one.z * side, bad]
	return best

## How high a boot stands with its ball here, on the ground: there, or if a stair or a ledge under its heel or toes would
## be in it, on that.
func carries(k: int, ball: Vector3, yaw: float) -> float:
	var turned: Basis = Basis(Vector3.UP, yaw)
	var space: PhysicsDirectSpaceState3D = _body.skeleton.get_world_3d().direct_space_state
	_boot.shape = _boots[k]
	_boot.transform = Transform3D(turned, ball)
	if space.intersect_shape(_boot, 1).is_empty():
		return ball.y
	var side: float = 1.0 if k == 0 else -1.0
	var rest: Vector3 = _body.rest[_body.id[StringName("ball_" + PersonBody.SIDES[k])]]
	var high: float = ball.y
	for i: int in [0, 1, 2, 5, 6, 7]:
		high = maxf(high, under(ball + turned * ((POINTS[i] * Vector3(side, 1.0, 1.0) - rest) * Vector3(1.0, 0.0, 1.0)), 0.24, 0.0))
	# Against the leg of a table or a wall there is nothing to stand on.
	_boot.transform.origin.y = high
	return high if high > ball.y and space.intersect_shape(_boot, 1).is_empty() else ball.y

## The same place, or if there is a wall before it, the foot of that wall. Beyond it the ground may be anything.
func this_side(from: Vector3, to: Vector3) -> Vector3:
	var high: Vector3 = Vector3(0.0, from.y + 0.55, 0.0)
	_ray.from = Vector3(from.x, 0.0, from.z) + high
	_ray.to = Vector3(to.x, 0.0, to.z) + high
	var hit: Dictionary = _body.skeleton.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.5:
		return to
	var n: Vector3 = ((hit["normal"] as Vector3) * Vector3(1.0, 0.0, 1.0)).normalized()
	return to + n * maxf(0.06 - (_ray.to - (hit["position"] as Vector3)).dot(n), 0.0)

## Whether a place is on the far side of something from where she is: her leg would have to go through it.
func _behind(from: Vector3, ball: Vector3) -> bool:
	for high: float in [0.12, 0.34]:
		var y: float = maxf(from.y, ball.y) + high
		_ray.from = Vector3(from.x, y, from.z)
		_ray.to = Vector3(ball.x, y, ball.z)
		if not _body.skeleton.get_world_3d().direct_space_state.intersect_ray(_ray).is_empty():
			return true
	return false

static func _far(one: Vector3) -> float:
	return Vector2(one.x, one.y).length() + absf(one.z) * 0.10

## Whether her two boots would be on top of each other.
func _near_other(a: Vector3, a_yaw: float, b: Vector3, b_yaw: float) -> bool:
	var heel_a: Vector3 = a - Vector3(sin(a_yaw), 0.0, cos(a_yaw)) * 0.15
	var heel_b: Vector3 = b - Vector3(sin(b_yaw), 0.0, cos(b_yaw)) * 0.15
	var flat: Vector3 = Vector3(1.0, 0.0, 1.0)
	var pair: PackedVector3Array = Geometry3D.get_closest_points_between_segments(a * flat, heel_a * flat, b * flat, heel_b * flat)
	return pair[0].distance_squared_to(pair[1]) < 0.0121

## How badly a boot stands here: 0 if it is all on one level and clear, and that level is about her own.
func _stands(k: int, ball: Vector3, yaw: float, level: float, hip: Vector3, ahead: Vector3) -> float:
	var turned: Basis = Basis(Vector3.UP, yaw)
	var side: float = 1.0 if k == 0 else -1.0
	var rest: Vector3 = _body.rest[_body.id[StringName("ball_" + PersonBody.SIDES[k])]]
	var over: Vector3 = Vector3(ball.x, maxf(ball.y, level), ball.z)
	# It comes down on what is under the ball of the foot. A higher stair under her toes doesn't carry it: that is in its way.
	var top: float = under(over, 0.16, 0.50)
	if not is_finite(top):
		return 9.0
	var most: float = top + ABOVE
	var low: float = top
	for i: int in [0, 5, 6, 7]:
		var y: float = under(over + turned * ((POINTS[i] * Vector3(side, 1.0, 1.0) - rest) * Vector3(1.0, 0.0, 1.0)), 0.16, 0.50)
		if y <= most:
			top = maxf(top, y)
		low = minf(low, y)
	# Half over an edge it can stand, but not as gladly.
	var bad: float = 0.0 if top - low < 0.02 else 0.12
	# At the top of a flight, on the landing sooner than one leg down the stairs.
	bad += maxf(absf(top - level) - 0.14, 0.0) * 4.0
	var space: PhysicsDirectSpaceState3D = _body.skeleton.get_world_3d().direct_space_state
	_boot.shape = _boots[k]
	_boot.transform = Transform3D(turned, Vector3(ball.x, top, ball.z))
	if not space.intersect_shape(_boot, 1).is_empty():
		bad += 0.5
	_boot.shape = _shin
	_boot.transform = _shin_from(k, Vector3(ball.x, top, ball.z), turned, hip, ahead)
	if not space.intersect_shape(_boot, 1).is_empty():
		bad += 0.4
	return bad

## The lower part of her shin, from above the ankle on.
var _shin: CapsuleShape3D = CapsuleShape3D.new()

## Where it is above a foot that stands here: to the knee, bent as much as it has to be under a hip as high as that.
func _shin_from(k: int, ball: Vector3, turned: Basis, hip: Vector3, ahead: Vector3) -> Transform3D:
	var ankle: Vector3 = _ankle_at(k, ball, turned)
	var line: Vector3 = hip - ankle
	var high: float = _body.thigh()
	var low: float = _body.leg_length - high
	var far: float = minf(line.length(), _body.leg_length * 0.998)
	line = line.normalized()
	var along: float = (low * low - high * high + far * far) / (2.0 * far)
	var out: Vector3 = (ahead - line * ahead.dot(line)).normalized()
	return _shin_at(k, ball, turned, ankle + line * along + out * sqrt(maxf(low * low - along * along, 0.0)))

func _ankle_at(k: int, ball: Vector3, turned: Basis) -> Vector3:
	var s: String = "_" + String(PersonBody.SIDES[k])
	return ball + turned * (_body.rest[_body.id[StringName("foot" + s)]] - _body.rest[_body.id[StringName("ball" + s)]]) + Vector3.UP * _body.ball_height

func _shin_at(k: int, ball: Vector3, turned: Basis, knee: Vector3) -> Transform3D:
	var ankle: Vector3 = _ankle_at(k, ball, turned)
	var up: Vector3 = (knee - ankle).normalized()
	return Transform3D(Basis(Quaternion(Vector3.UP, up)), ankle + up * (0.03 + _shin.height * 0.5))
