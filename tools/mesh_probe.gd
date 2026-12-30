class_name MeshProbe
extends Node3D
## Feels the house as it looks, not as it collides: turns the visible meshes near a set of places into
## something rays can hit. Used by the bakes and by the tests that check them.

const LAYER: int = 1 << 19
## Moving water, smoke, leaves and light are nothing to hold on to.
const NOTHING: Array[String] = ["water", "mist", "steam", "smoke", "flame", "motes", "wisp", "fuzz", "glow", "shadow"]

var world: Node
## More that is nothing, for a test that has no use for what gets out of the way by itself.
var nor: Array[String] = []
var _meshes: Array[MeshInstance3D] = []
var _done: Dictionary = {}

func _init(in_world: Node) -> void:
	world = in_world
	name = "MeshProbe"
	var player: Node = world.get_node_or_null(^"Player")
	for n: Node in world.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = n as MeshInstance3D
		# What only casts a shadow can't be felt.
		if m.mesh != null and m.is_visible_in_tree() and m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and (player == null or not player.is_ancestor_of(m)):
			_meshes.append(m)

func count() -> int:
	return _done.size()

## Makes everything that touches a box solid to this probe. Wait two physics frames before asking about it.
func feel(box: AABB) -> void:
	for m: MeshInstance3D in _meshes:
		if _done.has(m) or not box.intersects(m.global_transform * m.get_aabb()):
			continue
		_done[m] = true
		var faces: PackedVector3Array = _faces(m)
		if faces.is_empty():
			continue
		var tri: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		tri.backface_collision = true
		tri.set_faces(faces)
		var body: StaticBody3D = StaticBody3D.new()
		body.collision_layer = LAYER
		body.collision_mask = 0
		body.set_meta(&"mesh", m)
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = tri
		body.add_child(shape)
		add_child(body)
		body.global_transform = m.global_transform

func ray(from: Vector3, to: Vector3) -> Dictionary:
	return world.get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, LAYER))

## Where a surface really is, near a point on it: looks from outside, straight in. Empty if there is none within reach.
## A ray down the axis of something turned can slip between its triangles, so it looks again a hair to the side.
func snap(at: Vector3, out: Vector3, reach: float = 0.05) -> Dictionary:
	var side: Vector3 = out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized() * 0.0011
	for off: Vector3 in [Vector3.ZERO, side, side.cross(out) - side * 0.3]:
		var hit: Dictionary = ray(at + off + out * reach, at + off - out * reach)
		if not hit.is_empty():
			return hit
	return {}

## Height of whatever is under a point, or -INF.
func under(from: Vector3, reach: float) -> float:
	var hit: Dictionary = ray(from, from + Vector3.DOWN * reach)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF

## The highest line of a chair back, behind someone sitting with their eyes at a place and facing a way.
## INF if there is no back, or if it is a wall.
func ridge(eye: Vector3, way: Vector3) -> Vector3:
	var best: Vector3 = Vector3(0.0, -INF, 0.0)
	var at_best: float = 0.0
	for i: int in 45:
		var back: float = 0.08 + i * 0.02
		var p: Vector3 = eye - way * back
		p.y = under(p + Vector3.UP * 0.30, 1.0)
		if p.y > best.y + 0.002:
			best = p
			at_best = back
	var seat: float = under(eye + way * 0.10, 1.4)
	if not is_finite(best.y) or best.y - seat < 0.22:
		return Vector3.INF
	# It has to end behind.
	var past: float = under(eye - way * (at_best + 0.22) + Vector3.UP * 0.30, 1.0)
	return best if past < best.y - 0.12 else Vector3.INF

## The scene a hit mesh was placed as, such as "res://models/props/console.glb".
func model_of(hit: Dictionary) -> String:
	var n: Node = node_of(hit)
	return n.scene_file_path if n != null else ""

func node_of(hit: Dictionary) -> Node3D:
	if hit.is_empty():
		return null
	var n: Node = (hit["collider"] as Node).get_meta(&"mesh") as Node
	while n != null and n.scene_file_path.is_empty():
		n = n.get_parent()
	return n as Node3D

## The name of what covers a hit mesh there, or "" if that cannot be told.
func material_of(hit: Dictionary) -> String:
	if hit.is_empty():
		return ""
	var m: MeshInstance3D = (hit["collider"] as Node).get_meta(&"mesh") as MeshInstance3D
	# Jolt doesn't say which face it was, so look for the one the point lies in.
	var at: Vector3 = m.global_transform.affine_inverse() * (hit["position"] as Vector3)
	var near: float = INF
	var found: Material = null
	for i: int in m.mesh.get_surface_count():
		var mat: Material = m.get_active_material(i)
		if _is_nothing(m, mat):
			continue
		var data: Array = m.mesh.surface_get_arrays(i)
		if data.is_empty():
			continue
		var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		for f: int in range(0, faces.size(), 3):
			var a: Vector3 = v[faces[f]]
			var b: Vector3 = v[faces[f + 1]]
			var c: Vector3 = v[faces[f + 2]]
			var n: Vector3 = (b - a).cross(c - a)
			if n.length() < 1e-9:
				continue
			n = n.normalized()
			var off: float = absf((at - a).dot(n))
			if off > near or off > 0.004:
				continue
			var w: Vector3 = Geometry3D.get_triangle_barycentric_coords(at - n * (at - a).dot(n), a, b, c)
			if w.x > -0.01 and w.y > -0.01 and w.z > -0.01:
				near = off
				found = mat
	return found.resource_path.get_file() if found != null else ""

func _is_nothing(m: MeshInstance3D, mat: Material) -> bool:
	var name_: String = String(m.name).to_lower() + " " + (mat.resource_path.get_file() if mat != null else "")
	return (NOTHING + nor).any(func(w: String) -> bool: return w in name_)

## Every triangle of a mesh that is something, three points at a time.
func _faces(m: MeshInstance3D) -> PackedVector3Array:
	var faces: PackedVector3Array = PackedVector3Array()
	for i: int in m.mesh.get_surface_count():
		var mat: Material = m.get_active_material(i)
		if _is_nothing(m, mat):
			continue
		var data: Array = m.mesh.surface_get_arrays(i)
		if data.is_empty() or m.mesh is ArrayMesh and (m.mesh as ArrayMesh).surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		if data[Mesh.ARRAY_INDEX] == null:
			faces.append_array(v)
			continue
		for k: int in data[Mesh.ARRAY_INDEX] as PackedInt32Array:
			faces.append(v[k])
	return faces
