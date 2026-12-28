class_name PersonGrip
extends RefCounted
## Closes a hand on a thing by feel. Nobody posed these hands: each finger folds joint by joint until its pad
## meets the thing, going by how thick it is and how it lies, and the thumb looks for the other side of it.
## So a thin rail and a fat doorknob get different hands, and so will whatever is built next.
##
## Works in the hand's own space: the wrist at the origin, turned as on the resting figure.

const PALM: float = 0.018                       ## skin of the palm from the bones
const PAD: Array[float] = [0.011, 0.010, 0.0092] ## and of each part of a finger
const TIP: Array[float] = [0.0251, 0.0238, 0.0254, 0.0189, 0.0268]
const FAR: Array[float] = [1.50, 1.75, 1.10]     ## as far as each joint folds
const RATE: Array[float] = [0.050, 0.062, 0.034]
const THUMB_PAD: float = 0.0084

class Hold:
	var kind: StringName
	## How far each joint folds: three for each of four fingers.
	var fingers: PackedFloat32Array = PackedFloat32Array()
	var thumb: Array[Quaternion] = []
	## The middle of the thing, from the wrist.
	var middle: Vector3
	## How far each pad ends up from the thing: four fingers and the thumb.
	var gaps: PackedFloat32Array = PackedFloat32Array()

var _body: PersonBody
var _known: Dictionary[String, Hold] = {}

func _init(body: PersonBody) -> void:
	_body = body

## The hand for a thing. axis: which way it runs, in hand space, or zero for something round like a knob.
func find(k: int, kind: StringName, size: float, axis: Vector3) -> Hold:
	if axis.dot(Vector3(0.31, 0.83, 0.47)) < 0.0:
		axis = -axis
	var key: String = "%d %s %d %s" % [k, kind, roundi(size * 1000.0), axis.snappedf(0.06)]
	if not _known.has(key):
		_known[key] = _pinch(k, size * 0.5) if kind == &"pull" else _wrap(k, kind, size * 0.5, axis)
	return _known[key]

func _wrap(k: int, kind: StringName, r: float, axis: Vector3) -> Hold:
	var h: Hold = Hold.new()
	h.kind = kind
	var reach: Vector3 = _body.reach_way(k)
	var palm: Vector3 = _body.palm_rest(k)
	axis = (axis - palm * axis.dot(palm)).normalized() if axis != Vector3.ZERO else Vector3.ZERO
	# A knob sits further up the hand than a rail does.
	h.middle = reach * (0.082 if axis == Vector3.ZERO else 0.072) + palm * (PALM + r)
	for f: int in 4:
		var a: PackedFloat32Array = PackedFloat32Array([-0.08, 0.0, 0.0])
		# Lifted clear first, if it would start inside.
		while a[0] > -0.55 and _first(k, f, a, r, axis, h.middle, 0) < 3:
			a[0] -= 0.03
		var done: int = 0
		var pace: float = 1.0
		for step: int in 90:
			var was: PackedFloat32Array = a.duplicate()
			for j: int in range(done, 3):
				a[j] = minf(a[j] + RATE[j] * pace, FAR[j] * (0.75 if axis == Vector3.ZERO else 1.0))
			var met: int = _first(k, f, a, r, axis, h.middle, done)
			if met < 3:
				# Too far: back, and on more slowly until it only just touches.
				a = was
				pace *= 0.5
				if pace < 0.06:
					done = met + 1
					pace = 1.0
			if done == 3 or (a[2] >= FAR[2] * 0.75 - 0.001 and a == was and met == 3):
				break
		var joints: PackedVector3Array = _body.finger_joints(k, f, a, TIP[f])
		var gap: float = 1.0
		for j: int in 3:
			gap = minf(gap, _near(joints[j], joints[j + 1], h.middle, axis) - r - PAD[j])
		h.fingers.append_array(a)
		h.gaps.append(gap)
	_oppose(k, h, r, axis, Vector3.INF)
	return h

## A hand laid on something level, her wrist a little higher than her knuckles as it comes over an edge. tilt: how much, as
## the slope of the hand; shape: how the thing goes on from under the ball of her hand, as heights every 2 cm. Her fingers
## lie on it, or hang over the far side as far as they are let.
func laid(k: int, tilt: float, shape: PackedFloat32Array) -> Hold:
	var key: String = "%d laid %d" % [k, roundi(tilt * 100.0)]
	for y: float in shape:
		key += " %d" % roundi(y * 250.0)
	if _known.has(key):
		return _known[key]
	var h: Hold = Hold.new()
	h.kind = &"top"
	var reach: Vector3 = _body.reach_way(k)
	var palm: Vector3 = _body.palm_rest(k)
	palm = (palm - reach * palm.dot(reach)).normalized()
	# Straight down, as the hand sees it, and the ball of the hand that carries it.
	var down: Vector3 = (palm + reach * tilt).normalized()
	var level: Vector3 = (reach - palm * tilt).normalized()
	h.middle = reach * 0.088 + palm * PALM
	var top: float = h.middle.dot(down)
	for f: int in 4:
		var a: PackedFloat32Array = PackedFloat32Array([-0.75, 0.10, 0.06])
		# Down onto it from above, then each joint on by itself, as far as a hand at rest hangs.
		for part: Array in [[0, 0.30, 0], [1, 0.62, 1], [2, 0.42, 2]]:
			while a[part[0]] < part[1]:
				a[part[0]] += 0.02
				var joints: PackedVector3Array = _body.finger_joints(k, f, a, TIP[f])
				var room: float = INF
				for j: int in range(part[2], 3):
					for t: float in [0.25, 0.5, 0.75, 1.0]:
						var p: Vector3 = joints[j].lerp(joints[j + 1], t)
						room = minf(room, top - _under(shape, (p - h.middle).dot(level)) - p.dot(down) - PAD[j])
				if room < 0.0:
					a[part[0]] -= 0.02
					break
		h.fingers.append_array(a)
		var tip: Vector3 = _body.finger_joints(k, f, a, TIP[f])[3]
		h.gaps.append(top - _under(shape, (tip - h.middle).dot(level)) - tip.dot(down) - PAD[2])
	var cost: Callable = func(p: PackedFloat32Array) -> float:
		var joints: PackedVector3Array = _body.thumb_joints(k, _body.thumb_turns(k, p), TIP[4])
		var sum: float = 0.002 * (absf(p[0] - 0.55) + absf(p[1]) + absf(p[2] - 0.12) + absf(p[3] - 0.12)) + absf(top - joints[3].dot(down) - THUMB_PAD)
		for j: int in range(1, 3):
			sum += 3.0 * maxf(0.012 - (top - joints[j].dot(down)), 0.0)
		return sum
	var q: PackedFloat32Array = _search(cost, PackedFloat32Array([0.55, 0.0, 0.12, 0.12]), [-0.2, -1.0, -0.4, -0.3], [1.1, 1.2, 0.8, 0.8])
	h.thumb = _body.thumb_turns(k, q)
	h.gaps.append(cost.call(q))
	_known[key] = h
	return h

static func _under(shape: PackedFloat32Array, ahead: float) -> float:
	if shape.is_empty() or ahead <= 0.0:
		return 0.0
	var i: float = minf(ahead / 0.02, shape.size() - 1.0)
	# The corner may be anywhere between two of them.
	return maxf(shape[floori(i)], shape[mini(floori(i) + 1, shape.size() - 1)])

## The first part of a finger that is inside the thing, or 3.
func _first(k: int, f: int, a: PackedFloat32Array, r: float, axis: Vector3, middle: Vector3, from: int) -> int:
	var joints: PackedVector3Array = _body.finger_joints(k, f, a, TIP[f])
	for j: int in range(from, 3):
		if _near(joints[j].lerp(joints[j + 1], 0.3), joints[j + 1], middle, axis) < r + PAD[j]:
			return j
	return 3

## Something as thin as a lamp pull is taken between the thumb and the first two fingers.
func _pinch(k: int, r: float) -> Hold:
	var best: Hold = null
	# The finger comes to meet the thumb as much as the other way round.
	for i: int in 6:
		for j: int in 4:
			var h: Hold = Hold.new()
			h.kind = &"pull"
			var a: float = 0.20 + 0.14 * i
			var b: float = 0.45 + 0.22 * j
			for f: int in 4:
				h.fingers.append_array([a + 0.10 * f, b + 0.10 * f, 0.30 + 0.05 * f])
			var tip: PackedVector3Array = _body.finger_joints(k, 0, h.fingers.slice(0, 3), TIP[0])
			var way: Vector3 = (tip[3] - tip[2]).normalized()
			var pad: Vector3 = _body.palm_rest(k).rotated(_body.finger_axis(k, 0), a + b + 0.30)
			pad = (pad - way * pad.dot(way)).normalized()
			h.middle = tip[2].lerp(tip[3], 0.62) + pad * (PAD[2] + r)
			h.gaps.append(0.0)
			_oppose(k, h, r, Vector3.ZERO, h.middle + pad * (r + THUMB_PAD))
			if best == null or h.gaps[1] < best.gaps[1]:
				best = h
	return best

## Swings the thumb round to the other side. at: where its tip belongs, or anywhere on the thing that it can reach.
func _oppose(k: int, h: Hold, r: float, axis: Vector3, at: Vector3) -> void:
	var p: PackedFloat32Array = PackedFloat32Array([0.45, 0.45, 0.2, 0.2] if not at.is_finite() else [0.5, 0.0, 0.7, 0.1])
	var least: Array[float] = [-0.35, -0.3, -0.1, -0.1]
	var most: Array[float] = [1.25, 1.5, 0.95, 1.1]
	p = _search(func(q: PackedFloat32Array) -> float: return _thumb_cost(k, q, h, r, axis, at), p, least, most)
	h.thumb = _body.thumb_turns(k, p)
	var joints: PackedVector3Array = _body.thumb_joints(k, h.thumb, TIP[4])
	h.gaps.append(_near(joints[2], joints[3], h.middle, axis) - r - THUMB_PAD if not at.is_finite() else joints[2].lerp(joints[3], 0.62).distance_to(at))

## Feels its way to the least cost, a step at a time.
static func _search(cost: Callable, p: PackedFloat32Array, least: Array[float], most: Array[float]) -> PackedFloat32Array:
	var best: float = cost.call(p)
	var step: float = 0.32
	while step > 0.012:
		var better: bool = false
		for i: int in 4:
			for s: float in [1.0, -1.0]:
				var q: PackedFloat32Array = p.duplicate()
				q[i] = clampf(q[i] + s * step, least[i], most[i])
				var c: float = cost.call(q)
				if c < best - 1e-6:
					best = c
					p = q
					better = true
		if not better:
			step *= 0.5
	return p

func _thumb_cost(k: int, p: PackedFloat32Array, h: Hold, r: float, axis: Vector3, at: Vector3) -> float:
	var joints: PackedVector3Array = _body.thumb_joints(k, _body.thumb_turns(k, p), TIP[4])
	var cost: float = 0.0012 * (absf(p[0] - 0.45) + absf(p[2] - 0.25) + absf(p[3] - 0.3))
	if at.is_finite():
		return cost + joints[2].lerp(joints[3], 0.62).distance_to(at)
	var tip: Vector3 = joints[2].lerp(joints[3], 0.7)
	cost += absf(_near(joints[2].lerp(joints[3], 0.4), joints[3], h.middle, axis) - r - THUMB_PAD)
	for j: int in 2:
		cost += 3.0 * maxf(r + 0.010 - _near(joints[j], joints[j + 1], h.middle, axis), 0.0)
	# Across from the fingers, not beside them: the pads press toward one another.
	var out: Vector3 = tip - h.middle
	out -= axis * out.dot(axis)
	var across: Vector3 = _body.finger_joints(k, 1, h.fingers.slice(3, 6), TIP[1])[3] - h.middle
	across -= axis * across.dot(axis)
	return cost + 0.012 * (1.0 + out.normalized().dot(across.normalized()))

## From a bone to the middle of the thing.
static func _near(a: Vector3, b: Vector3, middle: Vector3, axis: Vector3) -> float:
	if axis == Vector3.ZERO:
		return Geometry3D.get_closest_point_to_segment(middle, a, b).distance_to(middle)
	# Along the axis nothing changes, so flatten it away.
	a -= middle + axis * (a - middle).dot(axis)
	b -= middle + axis * (b - middle).dot(axis)
	return Geometry3D.get_closest_point_to_segment(Vector3.ZERO, a, b).length()

## How a hand comes to a thing of this kind, in figure space: [fingers, palm].
static func way_to(kind: StringName, k: int, out: Vector3, along: Vector3) -> Array[Vector3]:
	var side: float = 1.0 if k == 0 else -1.0
	var into: Vector3 = -out
	var level: Vector3 = Vector3(into.x, 0.0, into.z).normalized()
	var inward: Vector3 = level.cross(Vector3.UP) * side if level != Vector3.ZERO else Vector3(-side, 0.0, 0.0)
	match kind:
		&"rail":
			# Over the top and a little across it, so the fingers hang down the far side.
			if along.z < 0.0:
				along = -along
			var far: Vector3 = along.cross(out).normalized()
			if far.x * side < 0.0:
				far = -far
			return [along * 0.74 + far * 0.67, into]
		&"knob":
			return [level * 0.86 + Vector3.UP * 0.30 + inward * 0.28, level * 0.55 + Vector3.DOWN * 0.80 + inward * 0.12]
		&"pull":
			return [level * 0.90 + inward * 0.30 + Vector3.DOWN * 0.12, inward * 0.75 + Vector3.DOWN * 0.60]
	# A cup or an upright bar: from its outer side, thumb toward her.
	var palm: Vector3 = inward * 0.80 + level * 0.60
	palm = (palm - along * palm.dot(along)).normalized()
	var fingers: Vector3 = along.cross(palm)
	if fingers.dot(level) < 0.0:
		fingers = -fingers
	return [fingers, palm]

## A thin flat thing such as a book, held at its edge: her fingers lie along under it and her thumb is on top.
## The point she holds is the lower corner of the edge.
func slab(k: int, thick: float) -> Hold:
	var key: String = "%d slab %d" % [k, roundi(thick * 1000.0)]
	if _known.has(key):
		return _known[key]
	var under: Hold = laid(k, 0.0, PackedFloat32Array())
	var h: Hold = Hold.new()
	h.kind = &"slab"
	h.fingers = under.fingers
	h.gaps = under.gaps.slice(0, 4)
	var reach: Vector3 = _body.reach_way(k)
	var palm: Vector3 = _body.palm_rest(k)
	palm = (palm - reach * palm.dot(reach)).normalized()
	var edge: float = 0.080
	h.middle = reach * edge + palm * PALM
	var top: float = PALM + thick
	var cost: Callable = func(p: PackedFloat32Array) -> float:
		var j: PackedVector3Array = _body.thumb_joints(k, _body.thumb_turns(k, p), TIP[4])
		var pad: Vector3 = j[2].lerp(j[3], 0.7)
		var sum: float = 0.0015 * (absf(p[0] - 0.4) + absf(p[2] - 0.2) + absf(p[3] - 0.3)) + absf(pad.dot(palm) - top - THUMB_PAD) + maxf(edge + 0.012 - pad.dot(reach), 0.0)
		# Round the edge, not through it.
		for i: int in 3:
			for t: float in [0.0, 0.5, 1.0]:
				var q: Vector3 = j[i].lerp(j[i + 1], t)
				var past: float = q.dot(reach) - edge + 0.007
				sum += 2.0 * maxf(minf(past, top + 0.007 - q.dot(palm)), 0.0)
		return sum
	var best: PackedFloat32Array
	var least: float = INF
	for from: Array in [[0.4, 0.4, 0.2, 0.2], [0.2, 1.0, 0.4, 0.3], [0.8, 0.8, 0.1, 0.6], [0.0, 0.6, 0.6, 0.6]]:
		var p: PackedFloat32Array = _search(cost, PackedFloat32Array(from), [-0.6, -0.6, -0.4, -0.4], [1.25, 1.7, 1.0, 1.2])
		if cost.call(p) < least:
			least = cost.call(p)
			best = p
	h.thumb = _body.thumb_turns(k, best)
	var joints: PackedVector3Array = _body.thumb_joints(k, h.thumb, TIP[4])
	h.gaps.append(absf(joints[2].lerp(joints[3], 0.7).dot(palm) - top - THUMB_PAD))
	_known[key] = h
	return h

## Part of the way from one hold to another.
static func mix(a: Hold, b: Hold, w: float) -> Hold:
	if w <= 0.0:
		return a
	if w >= 1.0:
		return b
	var h: Hold = Hold.new()
	h.kind = b.kind
	for i: int in 12:
		h.fingers.append(lerpf(a.fingers[i], b.fingers[i], w))
	for i: int in 3:
		h.thumb.append(a.thumb[i].slerp(b.thumb[i], w))
	h.middle = a.middle.lerp(b.middle, w)
	return h
