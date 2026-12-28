extends Node
## Joins the furniture into the few shapes that cast its shadows, in models/house_shadows.res, and makes the light copy of
## her that casts hers, models/person/shadow.res. Run after the scenes are built:
##   godot --headless --path . res://tools/bake_shadows.tscn

## Metres along and up that one shape covers. Lamps reach six or seven, and skip a shape they can't reach.
const CELL: Vector3 = Vector3(3.0, 2.6, 3.0)
## A plainer version of a thing will do if its surface is never further off than this.
const NEAR_ENOUGH: float = 0.021
## Points nearer together than this are joined: about what one dot of a lamp's shadow covers.
const WELD: float = 0.014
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
			@warning_ignore("integer_division")
			after += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		out.shapes[String(house.name)] = shapes
		out.things[String(house.name)] = things
		print("house shadows: %s, %d things with %d surfaces and %d triangles are now %d shapes with %d" % [house.name, things.size(), surfaces, before, shapes.size(), after])
	var err_her: Error = _her(PersonLook.PLAIN, PersonShadow.PATH)
	if err_her == OK:
		err_her = _her(PersonLook.FINE, PersonShadow.FINE_PATH)
	var err: Error = ResourceSaver.save(out, FurnitureShadows.PATH, ResourceSaver.FLAG_COMPRESS)
	if err == OK:
		err = err_her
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
	var size: float = at.basis.get_scale().abs()[at.basis.get_scale().abs().max_axis_index()]
	var index: PackedInt32Array = _plainer(mesh, i, NEAR_ENOUGH / size)
	var to: PackedVector3Array = all[0]
	var out: PackedInt32Array = all[1]
	var new: Dictionary[Vector3i, int] = {}
	var seen: Dictionary[Vector3i, bool] = {}
	var turned: bool = at.basis.determinant() < 0.0
	for k: int in range(0, index.size(), 3):
		var three: Vector3i = Vector3i.ZERO
		for j: int in 3:
			# Points this close together become one, and a triangle with two of them the same is gone.
			var p: Vector3 = at * points[index[k + ([0, 2, 1][j] if turned else j)]]
			var spot: Vector3i = Vector3i((p / WELD).round())
			if not new.has(spot):
				new[spot] = to.size()
				to.append(p)
			three[j] = new[spot]
		if three.x == three.y or three.y == three.z or three.z == three.x:
			continue
		# Always the smallest first, so that the same one is known again.
		while three.x > three.y or three.x > three.z:
			three = Vector3i(three.y, three.z, three.x)
		if not seen.has(three):
			seen[three] = true
			out.append_array([three.x, three.y, three.z])
	all[0] = to
	all[1] = out

## The coarsest of the plainer versions the importer has made of a surface that is never further off than this.
func _plainer(mesh: Mesh, i: int, near: float) -> PackedInt32Array:
	var index: PackedInt32Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX]
	for lod: Dictionary in RenderingServer.mesh_get_surface(mesh.get_rid(), i).get("lods", []):
		if float(lod["edge_length"]) > near:
			break
		var data: PackedByteArray = lod["index_data"]
		var wide: bool = mesh.surface_get_array_len(i) > 65535
		index = PackedInt32Array()
		@warning_ignore("integer_division")
		index.resize(data.size() / (4 if wide else 2))
		for k: int in index.size():
			index[k] = data.decode_u32(k * 4) if wide else data.decode_u16(k * 2)
	return index

## What she casts her shadow with: her own skin, clothes and hair, plainer, and without the shapes her face can make.
func _her(model: String, path: String) -> Error:
	var out: MeshLibrary = MeshLibrary.new()
	var before: int = 0
	var after: int = 0
	var figure: Node = (load(model) as PackedScene).instantiate()
	for n: Node in figure.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = n as MeshInstance3D
		var near: float = PersonShadow.CASTS.get(String(m.name), 0.0)
		if near <= 0.0:
			continue
		var plain: ArrayMesh = ArrayMesh.new()
		for i: int in m.mesh.get_surface_count():
			var from: Array = m.mesh.surface_get_arrays(i)
			@warning_ignore("integer_division")
			before += (from[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			var index: PackedInt32Array = _plainer(m.mesh, i, near)
			if model == PersonLook.FINE and m.name == &"Hair":
				index = _half_the_locks(from, index)
			var a: Array = _only_used(from, index)
			@warning_ignore("integer_division")
			after += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			plain.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, m.mesh.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		var id: int = out.get_last_unused_item_id()
		out.create_item(id)
		out.set_item_name(id, m.name)
		out.set_item_mesh(id, plain)
	figure.free()
	print("house shadows: her (%s), %d triangles are now %d" % [model.get_file(), before, after])
	return ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS)

## Her finer hair is in many more locks, and nobody can count them in a shadow. Each has a shade of its own to know it by.
func _half_the_locks(from: Array, index: PackedInt32Array) -> PackedInt32Array:
	var tones: PackedColorArray = from[Mesh.ARRAY_COLOR]
	var out: PackedInt32Array = PackedInt32Array()
	for k: int in range(0, index.size(), 3):
		if roundi(tones[index[k]].g * 255.0) % 2 == 0:
			out.append_array(index.slice(k, k + 3))
	return out

## The same surface with fewer triangles, and only the points those use.
func _only_used(from: Array, index: PackedInt32Array) -> Array:
	var count: int = (from[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var to: Dictionary[int, int] = {}
	var fresh: PackedInt32Array = PackedInt32Array()
	for v: int in index:
		if not to.has(v):
			to[v] = to.size()
		fresh.append(to[v])
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	for kind: int in Mesh.ARRAY_INDEX:
		if from[kind] == null:
			continue
		var each: int = from[kind].size() / count
		var some: Variant = from[kind].slice(0, 0)
		for v: int in to:
			some.append_array(from[kind].slice(v * each, (v + 1) * each))
		out[kind] = some
	out[Mesh.ARRAY_INDEX] = fresh
	return out
