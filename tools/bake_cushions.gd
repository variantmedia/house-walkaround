extends Node
## Cuts the soft parts of the furniture round every seat that gives into pieces small enough to take a dent.
## Writes models/person/cushions.res. Run after tools/bake_seats.tscn:
##   godot --headless --path . res://tools/bake_cushions.tscn

## No edge near a seat is longer than this.
const CUT: float = 0.055
## Round each seat, from under its eye point at the height of its cushion: left, up and the way it faces.
const NEAR: AABB = AABB(Vector3(-0.27, -0.12, -0.52), Vector3(0.54, 0.74, 0.82))

func _ready() -> void:
	Settings.persist = false
	InputRouter.simulated = true
	var world: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(world)
	await get_tree().physics_frame
	var shapes: SeatShapes = load("res://models/person/seats.res") as SeatShapes
	var player: Node = world.get_node(^"Player")
	var furniture: Array[MeshInstance3D] = []
	for n: Node in world.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = n as MeshInstance3D
		if m.mesh != null and not player.is_ancestor_of(m) and range(m.mesh.get_surface_count()).any(func(i: int) -> bool: return CushionMeshes.soft(m.get_active_material(i))):
			furniture.append(m)
	var out: CushionMeshes = CushionMeshes.new()
	# mesh name -> {"mesh": Mesh, "surfaces": which are soft, "zones": from the mesh's own space to that of each seat near it}
	var wanted: Dictionary = {}
	for n: Node in world.find_children("*", "Seat", true, false):
		var s: Seat = n as Seat
		var shape: Dictionary = shapes.find(s.eye_position())
		if not shape.get("soft", false):
			continue
		var way: Vector3 = Basis(Vector3.UP, s.facing_yaw()) * Vector3.FORWARD
		var heights: PackedFloat32Array = shape["heights"]
		var frame: Transform3D = Transform3D(Basis(Vector3.UP.cross(way), Vector3.UP, way), s.eye_position() + Vector3.UP * heights[7])
		var parts: Array = []
		for m: MeshInstance3D in furniture:
			var to_seat: Transform3D = frame.affine_inverse() * m.global_transform
			if not NEAR.intersects(to_seat * m.get_aabb()):
				continue
			var key: String = m.mesh.resource_path.get_file().replace(".glb::", " ")
			var soft: PackedInt32Array = PackedInt32Array()
			for i: int in m.mesh.get_surface_count():
				if CushionMeshes.soft(m.get_active_material(i)):
					soft.append(i)
			if not wanted.has(key):
				wanted[key] = {"mesh": m.mesh, "surfaces": soft, "zones": []}
			(wanted[key]["zones"] as Array).append(to_seat)
			parts.append({"node": world.get_path_to(m), "mesh": key, "surfaces": soft})
		if parts.is_empty():
			push_error("%s/%s is soft, but nothing round it is" % [s.get_parent().name, s.name])
		else:
			out.places[SeatShapes.key(s.eye_position())] = parts
		print("%s/%s: %s" % [s.get_parent().name, s.name, parts.map(func(p: Dictionary) -> String: return "%s %s" % [p["node"], p["surfaces"]])])
	for key: String in wanted.keys():
		var w: Dictionary = wanted[key]
		var fine: ArrayMesh = ArrayMesh.new()
		var before: int = 0
		var after: int = 0
		for i: int in w["surfaces"]:
			var a: Array = (w["mesh"] as Mesh).surface_get_arrays(i)
			@warning_ignore("integer_division")
			before += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			a = _cut(a, w["zones"])
			@warning_ignore("integer_division")
			after += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			fine.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		if after == before:
			# Only its box is near a seat, not the thing itself.
			for at: Vector3i in out.places:
				out.places[at] = (out.places[at] as Array).filter(func(p: Dictionary) -> bool: return p["mesh"] != key)
			continue
		out.meshes[key] = fine
		print("  %s: %d triangles, was %d" % [key, after, before])
	var err: Error = ResourceSaver.save(out, "res://models/person/cushions.res", ResourceSaver.FLAG_COMPRESS)
	print("%d soft seats, %d meshes, %s" % [out.places.size(), out.meshes.size(), error_string(err)])
	get_tree().quit()

## Halves every edge that is too long and near a seat, over and over. Whether an edge is halved depends on nothing but
## its two ends, so pieces that shared an edge still do.
func _cut(a: Array, zones: Array) -> Array:
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normal: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var tangent: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var colour: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	if colour.is_empty():
		colour.resize(at.size())
		colour.fill(Color.WHITE)
	var faces: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for round_: int in 7:
		var made: Dictionary[Vector2i, int] = {}
		var next: PackedInt32Array = PackedInt32Array()
		var any: bool = false
		for f: int in range(0, faces.size(), 3):
			var c: PackedInt32Array = [faces[f], faces[f + 1], faces[f + 2]]
			var mid: PackedInt32Array = [-1, -1, -1]
			var count: int = 0
			for e: int in 3:
				var i: int = c[e]
				var j: int = c[(e + 1) % 3]
				if not _long(at[i], at[j], zones):
					continue
				count += 1
				var key: Vector2i = Vector2i(mini(i, j), maxi(i, j))
				if not made.has(key):
					made[key] = at.size()
					at.append((at[key.x] + at[key.y]) * 0.5)
					normal.append((normal[key.x] + normal[key.y]).normalized())
					uv.append((uv[key.x] + uv[key.y]) * 0.5)
					colour.append(colour[key.x].lerp(colour[key.y], 0.5))
					var t: Vector3 = (Vector3(tangent[key.x * 4], tangent[key.x * 4 + 1], tangent[key.x * 4 + 2]) + Vector3(tangent[key.y * 4], tangent[key.y * 4 + 1], tangent[key.y * 4 + 2])).normalized()
					tangent.append_array([t.x, t.y, t.z, tangent[key.x * 4 + 3]])
				mid[e] = made[key]
			any = any or count > 0
			if count == 0:
				next.append_array(c)
			elif count == 3:
				next.append_array([c[0], mid[0], mid[2], mid[0], c[1], mid[1], mid[2], mid[1], c[2], mid[0], mid[1], mid[2]])
			elif count == 1:
				var e: int = 0 if mid[0] >= 0 else 1 if mid[1] >= 0 else 2
				next.append_array([c[e], mid[e], c[(e + 2) % 3], mid[e], c[(e + 1) % 3], c[(e + 2) % 3]])
			else:
				# The two halved edges meet at one corner: cut that off, then split what is left.
				var whole: int = 0 if mid[0] < 0 else 1 if mid[1] < 0 else 2
				var p: int = c[whole]
				var q: int = c[(whole + 1) % 3]
				var r: int = c[(whole + 2) % 3]
				var qr: int = mid[(whole + 1) % 3]
				var rp: int = mid[(whole + 2) % 3]
				next.append_array([qr, r, rp, p, q, qr, p, qr, rp])
		faces = next
		if not any:
			break
	# The way each place faces, whatever seams run through it.
	var sum: Dictionary[Vector3i, Vector3] = {}
	for i: int in at.size():
		var key: Vector3i = Vector3i((at[i] * 5000.0).round())
		sum[key] = sum.get(key, Vector3.ZERO) + normal[i]
	var facing: PackedFloat32Array = PackedFloat32Array()
	for i: int in at.size():
		var n: Vector3 = sum[Vector3i((at[i] * 5000.0).round())]
		n = n.normalized() if n.length() > 0.05 else normal[i]
		facing.append_array([n.x, n.y, n.z])
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = at
	out[Mesh.ARRAY_NORMAL] = normal
	out[Mesh.ARRAY_TANGENT] = tangent
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_COLOR] = colour
	out[Mesh.ARRAY_CUSTOM0] = facing
	out[Mesh.ARRAY_INDEX] = faces
	return out

func _long(a: Vector3, b: Vector3, zones: Array) -> bool:
	for z: Transform3D in zones:
		if (z.basis * (b - a)).length() > CUT:
			# Long edges can cross a seat with neither their ends nor their middle near it.
			for f: float in [0.5, 0.0, 1.0, 0.25, 0.75]:
				# Symmetrical, so that it is the same from either side.
				if NEAR.has_point(z * ((a + b) * 0.5 + (b - a) * (f - 0.5))):
					return true
	return false
