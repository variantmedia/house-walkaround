extends Node
## Cuts her into convex pieces, one or a few for each bone, from her clothes and skin as they are drawn, so that her hands
## can feel the rest of her. Run it after either version of her has been rebuilt:
##   godot --headless --path . res://tools/bake_body.tscn

const MESHES: Array[StringName] = [&"Jumper", &"Jeans", &"Skin", &"Scalp"]
## Long parts are cut across, so that a piece follows how they taper and swell.
const CUTS: Dictionary[StringName, int] = {&"thigh": 2, &"thigh_twist": 2, &"calf": 3, &"upperarm": 2, &"forearm": 2}
const NEXT: Dictionary[StringName, StringName] = {&"thigh": &"calf", &"thigh_twist": &"calf", &"calf": &"foot", &"upperarm": &"forearm", &"forearm": &"hand"}
## What nothing of hers will ever feel.
const NOT: Array[String] = ["eye", "tail", "foot", "ball", "jaw"]
## A piece reaches this far into its neighbours, or a fingertip could slip in between.
const SHARE: float = 0.3
const LAPS: float = 0.015
const WAYS: int = 90

func _ready() -> void:
	var out: BodyShapes = BodyShapes.new()
	out.plain = _cut(PersonLook.PLAIN)
	out.fine = _cut(PersonLook.FINE)
	var failed: int = ResourceSaver.save(out, BodyShapes.PATH, ResourceSaver.FLAG_COMPRESS)
	print("body: %d and %d pieces of her, %s" % [out.plain.size(), out.fine.size(), error_string(failed)])
	get_tree().quit()

func _cut(path: String) -> Array[Dictionary]:
	var model: Node = (load(path) as PackedScene).instantiate()
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var points: Dictionary[String, PackedVector3Array] = {}
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = n as MeshInstance3D
		if not MESHES.has(m.name):
			continue
		for s: int in m.mesh.get_surface_count():
			_gather(m, m.mesh.surface_get_arrays(s), skeleton, points)
	var out: Array[Dictionary] = []
	for bone: String in points:
		var home: Vector3 = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin
		var kind: StringName = StringName(bone.trim_suffix("_l").trim_suffix("_r"))
		var cuts: int = CUTS.get(kind, 1)
		var along: Vector3 = Vector3.UP
		if cuts > 1:
			along = (skeleton.get_bone_global_rest(skeleton.find_bone(String(NEXT[kind]) + bone.right(2))).origin - home).normalized()
		var low: float = INF
		var high: float = -INF
		for v: Vector3 in points[bone]:
			low = minf(low, (v - home).dot(along))
			high = maxf(high, (v - home).dot(along))
		for c: int in cuts:
			var from: float = lerpf(low, high, float(c) / cuts) - LAPS
			var to: float = lerpf(low, high, float(c + 1) / cuts) + LAPS
			var some: PackedVector3Array = PackedVector3Array()
			for v: Vector3 in points[bone]:
				var t: float = (v - home).dot(along)
				if cuts == 1 or (t >= from and t <= to):
					some.append(v - home)
			if some.size() > 8:
				out.append({"bone": StringName(bone), "points": _corners(some)})
	model.free()
	return out

func _gather(m: MeshInstance3D, a: Array, skeleton: Skeleton3D, points: Dictionary[String, PackedVector3Array]) -> void:
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	@warning_ignore("integer_division")
	var per: int = bones.size() / at.size()
	var of: PackedStringArray = PackedStringArray()
	for i: int in m.skin.get_bind_count():
		var b: int = m.skin.get_bind_bone(i)
		of.append(skeleton.get_bone_name(b) if b >= 0 else String(m.skin.get_bind_name(i)))
	for v: int in at.size():
		var most: float = 0.0
		for j: int in per:
			most = maxf(most, weights[v * per + j])
		for j: int in per:
			var w: float = weights[v * per + j]
			var bone: String = of[bones[v * per + j]]
			if w < maxf(SHARE, most * 0.75) or NOT.any(func(n: String) -> bool: return bone.begins_with(n)):
				continue
			if not points.has(bone):
				points[bone] = PackedVector3Array()
			points[bone].append(at[v])

## The outermost points, in many directions: enough to give the shape to a millimetre or two.
func _corners(all: PackedVector3Array) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in WAYS:
		var y: float = 1.0 - 2.0 * (i + 0.5) / WAYS
		var a: float = i * PI * (3.0 - sqrt(5.0))
		var way: Vector3 = Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var best: Vector3 = all[0]
		for v: Vector3 in all:
			if v.dot(way) > best.dot(way):
				best = v
		if not out.has(best):
			out.append(best)
	return out
