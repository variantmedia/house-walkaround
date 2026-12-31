class_name SelfLook
extends RefCounted
## Measures how far her hands and forearms are in the rest of her, against her clothes and skin as they are drawn.
## Her body is skinned here, triangle by triangle, near her hands. From a point of a hand lines go out all round: if most
## of them first meet the back of a surface, that point is inside it, and the shortest says how far.

const WAYS: int = 14
const BODY: Array[StringName] = [&"Jumper", &"Jeans", &"Skin"]
const PARTS: Array[Array] = [
	["fingers", &"Skin", ["index", "middle", "ring", "little", "thumb"], 90],
	["palm", &"Skin", ["hand"], 40],
	["forearm", &"Jumper", ["forearm"], 60],
]

class Found:
	var part: String
	var into: String
	var deep: float = 0.0
	## Where, in the world.
	var at: Vector3
	## Which side the hand is, 0 left and 1 right.
	var k: int = 0

var _her: Person
var _skeleton: Skeleton3D
var _shape: PersonShape
var _space: RID
var _bodies: Dictionary[String, RID] = {}
var _faces: Dictionary[String, ConcavePolygonShape3D] = {}
var _asked: PhysicsDirectSpaceState3D
var _front: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _both: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
## For each mesh: its triangles, sorted by what carries them: "arm0", "arm1", or the rest of her.
var _tris: Dictionary[StringName, Dictionary] = {}
var _every: Dictionary[String, int] = {}
var _ways: PackedVector3Array = PackedVector3Array()

func _init(her: Person) -> void:
	_her = her
	_shape = PersonShape.new(her)
	_skeleton = her.body.skeleton
	_space = PhysicsServer3D.space_create()
	PhysicsServer3D.space_set_active(_space, true)
	_asked = PhysicsServer3D.space_get_direct_state(_space)
	_both.hit_back_faces = true
	_front.hit_back_faces = false
	# Each garment for itself: under her jumper a point is outside her jeans.
	for i: int in 9:
		@warning_ignore("integer_division")
		var name_: String = "%s %s" % [BODY[i / 3], ["body", "arm0", "arm1"][i % 3]]
		var b: RID = PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_set_space(b, _space)
		PhysicsServer3D.body_set_collision_layer(b, 1 << i)
		_faces[name_] = ConcavePolygonShape3D.new()
		_faces[name_].backface_collision = true
		PhysicsServer3D.body_add_shape(b, _faces[name_].get_rid())
		_bodies[name_] = b
	for i: int in WAYS:
		var y: float = 1.0 - 2.0 * (i + 0.5) / WAYS
		var a: float = i * PI * (3.0 - sqrt(5.0))
		_ways.append(Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)))
	for name_: StringName in BODY:
		_sort(name_)

func let_go() -> void:
	for b: RID in _bodies.values():
		PhysicsServer3D.free_rid(b)
	PhysicsServer3D.free_rid(_space)

func _sort(name_: StringName) -> void:
	var m: MeshInstance3D = _her.find_child(name_, true, false) as MeshInstance3D
	var a: Array = m.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	@warning_ignore("integer_division")
	var per: int = bones.size() / at.size()
	var of: PackedInt32Array = PackedInt32Array()
	of.resize(m.skin.get_bind_count())
	for i: int in of.size():
		var b: int = m.skin.get_bind_bone(i)
		var bone: String = _skeleton.get_bone_name(b) if b >= 0 else String(m.skin.get_bind_name(i))
		var arm: bool = false
		for f: String in ["forearm", "hand", "index", "middle", "ring", "little", "thumb", "upperarm"]:
			arm = arm or bone.begins_with(f)
		of[i] = (1 if bone.ends_with("_l") else 2) if arm else 0
	var whose: PackedByteArray = PackedByteArray()
	whose.resize(at.size())
	for v: int in at.size():
		var sum: Vector3 = Vector3.ZERO
		for j: int in per:
			sum[of[bones[v * per + j]]] += weights[v * per + j]
		whose[v] = sum.max_axis_index()
	var out: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t: int in range(0, index.size(), 3):
		var w: int = whose[index[t]]
		if w == whose[index[t + 1]] and w == whose[index[t + 2]]:
			out[w].append_array([index[t], index[t + 1], index[t + 2]])
	_tris[name_] = {"at": at, "bones": bones, "weights": weights, "per": per, "skin": m.skin, "of": {"body": out[0], "arm0": out[1], "arm1": out[2]}}

## Skins what of her is near her hands.
func _dress() -> void:
	var near: Array[AABB] = []
	var home: Transform3D = _skeleton.global_transform
	for k: int in 2:
		var elbow: Vector3 = home * _skeleton.get_bone_global_pose(_her.body.id[&"forearm_l" if k == 0 else &"forearm_r"]).origin
		var hand: Transform3D = home * _skeleton.get_bone_global_pose(_her.body.id[&"hand_l" if k == 0 else &"hand_r"])
		var box: AABB = AABB(elbow, Vector3.ZERO).expand(hand.origin).expand(hand * (_her.body.reach_way(k) * 0.17))
		near.append(box.grow(0.24))
	for name_: StringName in BODY:
		var m: Dictionary = _tris[name_]
		var skin: Skin = m["skin"]
		var turned: Array[Transform3D] = []
		for i: int in skin.get_bind_count():
			var b: int = skin.get_bind_bone(i)
			turned.append(home * _skeleton.get_bone_global_pose(b if b >= 0 else _skeleton.find_bone(skin.get_bind_name(i))) * skin.get_bind_pose(i))
		var at: PackedVector3Array = m["at"]
		var bones: PackedInt32Array = m["bones"]
		var weights: PackedFloat32Array = m["weights"]
		var per: int = m["per"]
		var now: PackedVector3Array = PackedVector3Array()
		now.resize(at.size())
		for v: int in at.size():
			# The bone it mostly follows says well enough whether it is near.
			var q: Vector3 = turned[bones[v * per]] * at[v]
			if not (near[0].has_point(q) or near[1].has_point(q)):
				now[v] = Vector3.INF
				continue
			var p: Vector3 = Vector3.ZERO
			for j: int in per:
				var w: float = weights[v * per + j]
				if w > 0.0:
					p += turned[bones[v * per + j]] * at[v] * w
			now[v] = p
		for whose: String in m["of"]:
			var list: PackedInt32Array = m["of"][whose]
			var faces: PackedVector3Array = PackedVector3Array()
			for t: int in range(0, list.size(), 3):
				var a: Vector3 = now[list[t]]
				var b: Vector3 = now[list[t + 1]]
				var c: Vector3 = now[list[t + 2]]
				if a.x < INF and b.x < INF and c.x < INF:
					faces.append_array([a, b, c])
			var key: String = "%s %s" % [name_, whose]
			PhysicsServer3D.body_set_shape_disabled(_bodies[key], 0, faces.is_empty())
			if not faces.is_empty():
				_faces[key].set_faces(faces)

## How far a point is inside any of her clothes or her skin. whose: 0 the rest of her, 1 and 2 her arms.
func inside_of(at: Vector3, whose: int) -> float:
	var most: float = 0.0
	for i: int in 3:
		most = maxf(most, inside(at, 1 << (i * 3 + whose)))
	return most

## How far a point is inside what is on a layer, 0 if it is outside.
func inside(at: Vector3, layer: int) -> float:
	_both.collision_mask = layer
	_front.collision_mask = layer
	var backs: int = 0
	var fronts: int = 0
	var least: float = INF
	for way: Vector3 in _ways:
		_both.from = at
		_both.to = at + way * 0.35
		var hit: Dictionary = _asked.intersect_ray(_both)
		# Out through her collar or under the hem says nothing.
		if not hit.is_empty():
			_front.from = at
			_front.to = _both.to
			var other: Dictionary = _asked.intersect_ray(_front)
			var far: float = at.distance_to(hit["position"])
			if not other.is_empty() and at.distance_to(other["position"]) < far + 0.0005:
				fronts += 1
			else:
				backs += 1
				least = minf(least, far)
		if fronts > 2:
			return 0.0
	return least if backs >= 6 else 0.0

## Looks at both hands and forearms once.
func see() -> Array[Found]:
	_dress()
	var out: Array[Found] = []
	for k: int in 2:
		for part: Array in PARTS:
			var bones: Array[String] = []
			for b: String in part[2]:
				for id: String in _her.body.id:
					if id.begins_with(b) and id.ends_with("_l" if k == 0 else "_r"):
						bones.append(id)
			var key: String = "%s%d" % [part[0], k]
			if not _every.has(key):
				_every[key] = maxi(roundi(float(_shape.part(part[1], bones).size()) / int(part[3])), 1)
			var points: PackedVector3Array = _shape.part(part[1], bones, _every[key])
			var elbow: Vector3 = _skeleton.global_transform * _skeleton.get_bone_global_pose(_her.body.id[&"forearm_l" if k == 0 else &"forearm_r"]).origin
			for into: Array in [["body", 0], ["other arm", 2 if k == 0 else 1]]:
				var f: Found = Found.new()
				f.part = part[0]
				f.into = into[0]
				f.k = k
				for p: Vector3 in points:
					# The crook of her arm is part of both.
					if part[0] == "forearm" and p.distance_to(elbow) < 0.10:
						continue
					var deep: float = inside_of(p, into[1])
					if deep > f.deep:
						f.deep = deep
						f.at = p
				out.append(f)
	return out
