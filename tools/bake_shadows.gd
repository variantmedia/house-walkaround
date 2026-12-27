extends Node
## Joins the furniture into the few shapes that cast its shadows. Writes models/house_shadows.res. Run after the scenes
## are built:
##   godot --headless --path . res://tools/bake_shadows.tscn

## Metres along and up that one shape covers. Lamps reach six or seven, and skip a shape they can't reach.
const CELL: Vector3 = Vector3(3.0, 2.6, 3.0)
## A plainer version of a thing will do if its surface is never further off than this.
const NEAR_ENOUGH: float = 0.004
## Things that belong to these move by themselves, or in somebody's hand.
const STILL: PackedStringArray = ["furnished.gd"]

func _ready() -> void:
	Settings.persist = false
	InputRouter.simulated = true
	FurnitureShadows.in_use = false
	var world: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(world)
	await get_tree().physics_frame
	var out: FurnitureShadows = FurnitureShadows.new()
	for house: Node3D in [world.get_node(^"Cottage"), world.get_node(^"Annex")]:
		var cells: Dictionary[Vector3i, Array] = {}
		var things: Dictionary[NodePath, AABB] = {}
		var before: int = 0
		var surfaces: int = 0
		for n: Node in house.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = n as MeshInstance3D
			if not _stands_still(m, house):
				continue
			var at: Transform3D = house.global_transform.affine_inverse() * m.global_transform
			var box: AABB = at * m.get_aabb()
			var cell: Vector3i = Vector3i((box.get_center() / CELL).floor())
			var all: Array = cells.get_or_add(cell, [PackedVector3Array(), PackedInt32Array()])
			for i: int in m.mesh.get_surface_count():
				before += m.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size() / 3
				surfaces += 1
				if _casts(m.get_active_material(i)):
					_join(all, m.mesh, i, at)
			things[house.get_path_to(m)] = box
		var shapes: Array[ArrayMesh] = []
		var after: int = 0
		for cell: Vector3i in cells:
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = cells[cell][0]
			a[Mesh.ARRAY_INDEX] = cells[cell][1]
			if (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
				continue
			# Plainer versions of the joined shape too, for when she is further away.
			var plainer: ImporterMesh = ImporterMesh.new()
			plainer.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
			plainer.generate_lods(25.0, 60.0, [])
			shapes.append(plainer.get_mesh())
			after += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		out.shapes[String(house.name)] = shapes
		out.things[String(house.name)] = things
		print("house shadows: %s, %d things with %d surfaces and %d triangles are now %d shapes with %d" % [house.name, things.size(), surfaces, before, shapes.size(), after])
	var err: Error = ResourceSaver.save(out, FurnitureShadows.PATH, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("house shadows: " + error_string(err))
	get_tree().quit(0 if err == OK else 1)

func _stands_still(m: MeshInstance3D, house: Node) -> bool:
	if m.mesh == null or m.skin != null or m.layers != 4 or m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or not m.is_visible_in_tree():
		return false
	var above: Node = m
	while above != house:
		if above.get_script() != null and not STILL.has((above.get_script() as Script).resource_path.get_file()):
			return false
		above = above.get_parent()
	# Cloth and leaves that the wind moves are bent by their shader, and have to cast for themselves. Glass and flames
	# cast nothing, so whatever has some can still be joined without them.
	for i: int in m.mesh.get_surface_count():
		var mat: Material = m.get_active_material(i)
		if mat is ShaderMaterial and not _casts(mat) and not (mat as ShaderMaterial).shader.code.contains("shadows_disabled"):
			return false
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]:
			return false
	return true

## Clear things cast no shadow.
func _casts(mat: Material) -> bool:
	if mat is ShaderMaterial:
		return (mat as ShaderMaterial).shader.resource_path.get_file() in ["solid.gdshader", "wood_floor.gdshader", "bar_top.gdshader", "television.gdshader", "bar_mirror.gdshader"]
	return mat == null or (mat as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED

func _join(all: Array, mesh: Mesh, i: int, at: Transform3D) -> void:
	var a: Array = mesh.surface_get_arrays(i)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var size: float = at.basis.get_scale().abs()[at.basis.get_scale().abs().max_axis_index()]
	# The importer has already made plainer versions, coarser and coarser.
	for lod: Dictionary in RenderingServer.mesh_get_surface(mesh.get_rid(), i).get("lods", []):
		if float(lod["edge_length"]) * size > NEAR_ENOUGH:
			break
		var data: PackedByteArray = lod["index_data"]
		var wide: bool = points.size() > 65535
		var plain: PackedInt32Array = PackedInt32Array()
		plain.resize(data.size() / (4 if wide else 2))
		for k: int in plain.size():
			plain[k] = data.decode_u32(k * 4) if wide else data.decode_u16(k * 2)
		index = plain
	var to: PackedVector3Array = all[0]
	var out: PackedInt32Array = all[1]
	var new: Dictionary[Vector3, int] = {}
	var turned: bool = at.basis.determinant() < 0.0
	for k: int in range(0, index.size(), 3):
		for j: int in [0, 2, 1] if turned else [0, 1, 2]:
			var p: Vector3 = points[index[k + j]]
			if not new.has(p):
				new[p] = to.size()
				to.append(at * p)
			out.append(new[p])
	all[0] = to
	all[1] = out
