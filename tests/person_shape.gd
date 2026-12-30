class_name PersonShape
extends RefCounted
## Where her sleeves, hands and jumper really are in a pose, vertex by vertex. The game only ever works this out on the
## graphics card, so tests that ask whether she touches a thing or has sunk into it need it done again here.

var _skeleton: Skeleton3D
var _touch: PersonTouch
## mesh name -> {at, bones, weights, skin, per}
var _meshes: Dictionary[StringName, Dictionary] = {}
var _picked: Dictionary[String, PackedInt32Array] = {}

func _init(her: Person) -> void:
	_touch = her.touch
	_skeleton = her.find_children("*", "Skeleton3D", true, false)[0]
	for name_: StringName in [&"Jumper", &"Skin", &"Jeans", &"Boots"]:
		var m: MeshInstance3D = her.find_child(name_, true, false) as MeshInstance3D
		var a: Array = m.mesh.surface_get_arrays(0)
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var binds: Array[int] = []
		for i: int in m.skin.get_bind_count():
			var b: int = m.skin.get_bind_bone(i)
			binds.append(b if b >= 0 else _skeleton.find_bone(m.skin.get_bind_name(i)))
		@warning_ignore("integer_division")
		_meshes[name_] = {"at": at, "bones": bones, "weights": a[Mesh.ARRAY_WEIGHTS], "skin": m.skin, "binds": binds, "per": bones.size() / at.size(), "of": m}

## Every few vertices that mostly follow any of some bones, in the world.
func part(mesh: StringName, follow: Array[String], every: int = 1) -> PackedVector3Array:
	var m: Dictionary = _meshes[mesh]
	var per: int = m["per"]
	var bones: PackedInt32Array = m["bones"]
	var weights: PackedFloat32Array = m["weights"]
	var binds: Array[int] = m["binds"]
	var key: String = "%s %s %d" % [mesh, follow, every]
	if not _picked.has(key):
		var list: PackedInt32Array = PackedInt32Array()
		var wanted: Array[int] = []
		for i: int in binds.size():
			var bone: String = _skeleton.get_bone_name(binds[i])
			if follow.any(func(f: String) -> bool: return bone.begins_with(f)):
				wanted.append(i)
		for v: int in (m["at"] as PackedVector3Array).size():
			var w: float = 0.0
			for j: int in per:
				if wanted.has(bones[v * per + j]):
					w += weights[v * per + j]
			if w > 0.5:
				list.append(v)
		var some: PackedInt32Array = PackedInt32Array()
		for i: int in range(0, list.size(), every):
			some.append(list[i])
		_picked[key] = some
	var skin: Skin = m["skin"]
	var turned: Array[Transform3D] = []
	for i: int in binds.size():
		turned.append(_skeleton.global_transform * _skeleton.get_bone_global_pose(binds[i]) * skin.get_bind_pose(i))
	var out: PackedVector3Array = PackedVector3Array()
	var at: PackedVector3Array = m["at"]
	for v: int in _picked[key]:
		var p: Vector3 = Vector3.ZERO
		for j: int in per:
			var w: float = weights[v * per + j]
			if w > 0.0:
				p += turned[bones[v * per + j]] * at[v] * w
		out.append(_touch.pressed(mesh, p))
	return out
