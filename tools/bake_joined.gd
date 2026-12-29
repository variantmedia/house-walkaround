extends Node
## Joins what never moves into the few pieces that scripts/world/joined.gd describes, in models/joined.res. Run after
## the scenes are built:
##   godot --headless --path . res://tools/bake_joined.tscn

const PLACES: PackedStringArray = ["Cottage", "Annex", "Pool", "Garden"]
## Metres of the garden and of its pool that one piece covers. A house is one piece.
const PLOT: float = 14.0
## Metres that one shadow covers. Lamps skip those they can't reach.
const CELL: float = 7.0
## Where a storey of a house ends and the next begins.
## As plain lists: typed as packed ones they were misread here, differently each time, and storeys ran together.
const STOREYS: Dictionary = {"Cottage": [3.42], "Annex": [2.95, 5.95]}
## From where the joined furniture is drawn, nobody can see that a surface is this much out of place.
const PLAINER: float = 0.004
## Furniture that is no longer drawn from further off than this, at full draw distance, is left out.
const LEAST_REACH: float = 29.0
const WELD: float = 0.001
const INDOOR: int = 4
const KINDS: int = 0xff

func _ready() -> void:
	Settings.persist = false
	InputRouter.simulated = true
	# The plain materials: scripts/world/finish.gd puts the others on.
	Settings.set_preset(Settings.Preset.PERFORMANCE)
	Settings.graphics["view_distance"] = 1.0
	Settings.commit()
	JoinedUp.in_use = false
	var world: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(world)
	await get_tree().physics_frame
	var out: Joined = Joined.new()
	var always: Dictionary[Array, Array] = {}
	var distant: Dictionary[Array, Array] = {}
	var shadows: Dictionary[Array, Array] = {}
	var left: Dictionary[String, int] = {}
	for place: String in PLACES:
		var house: Node3D = world.get_node(place)
		for n: Node in house.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = n as MeshInstance3D
			if not _stands_still(m, house):
				continue
			var box: AABB = m.global_transform * m.get_aabb()
			var middle: Vector3 = box.get_center()
			if m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and m.layers & 3 != 0 and _keeps_its_shape(m):
				_put(shadows, [place, m.layers, Vector3i((middle / CELL).floor())], m)
				out.cast[world.get_path_to(m)] = box
			if m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				continue
			var why: String = _cannot_join(m)
			if why != "":
				var note: String = "%s: %s" % [place, why]
				left[note] = left.get(note, 0) + m.mesh.get_surface_count()
			elif m.visibility_range_end == 0.0 and m.visibility_range_begin == 0.0:
				if _looks_lived_in(m) and not m.global_transform.is_equal_approx(Transform3D.IDENTITY):
					left["%s: lived-in" % place] = left.get("%s: lived-in" % place, 0) + m.mesh.get_surface_count()
					continue
				var plot: Vector2i = Vector2i.ZERO if STOREYS.has(place) else Vector2i((Vector2(middle.x, middle.z) / PLOT).floor())
				_put(always, [place, m.layers, plot], m)
				out.drawn[world.get_path_to(m)] = box
			elif m.layers & KINDS == INDOOR and m.visibility_range_end >= LEAST_REACH and m.visibility_range_begin == 0.0 and STOREYS.has(place):
				var storey: int = 0
				for top: float in STOREYS[place]:
					storey += 1 if middle.y > top else 0
				_put(distant, [place, storey, m.visibility_range_end], m)
	for key: Array in always:
		out.always.append({"mesh": _join(always[key], 0.0), "layers": key[1]})
	for key: Array in distant:
		var box: AABB = AABB()
		var things: Dictionary[NodePath, AABB] = {}
		for m: MeshInstance3D in distant[key]:
			var one: AABB = m.global_transform * m.get_aabb()
			box = one if things.is_empty() else box.merge(one)
			things[world.get_path_to(m)] = one
		var mesh: ArrayMesh = _join(distant[key], PLAINER)
		var before: int = 0
		for m: MeshInstance3D in distant[key]:
			before += m.mesh.get_surface_count()
		if mesh.get_surface_count() < before:
			out.distant.append({"mesh": mesh, "house": key[0], "box": box, "things": things})
	for key: Array in shadows:
		out.shadows.append({"mesh": _shade(shadows[key]), "layers": key[1]})
	_say("always drawn", always, out.always)
	_say("drawn from far off", distant, out.distant)
	_say("shadows", shadows, out.shadows)
	print("joined: surfaces left as they are ", left)
	var err: Error = ResourceSaver.save(out, Joined.PATH, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("joined: " + error_string(err))
	get_tree().quit(0 if err == OK else 1)

func _put(all: Dictionary[Array, Array], key: Array, m: MeshInstance3D) -> void:
	if not all.has(key):
		all[key] = []
	all[key].append(m)

func _say(what: String, from: Dictionary[Array, Array], to: Array[Dictionary]) -> void:
	var things: int = 0
	var before: int = 0
	var after: int = 0
	var triangles: Vector2i = Vector2i.ZERO
	for key: Array in from:
		for m: MeshInstance3D in from[key]:
			things += 1
			before += m.mesh.get_surface_count()
			triangles.x += _triangles(m.mesh)
	for one: Dictionary in to:
		after += (one["mesh"] as Mesh).get_surface_count()
		triangles.y += _triangles(one["mesh"])
	print("joined: %s: %d things with %d surfaces and %d triangles are now %d pieces with %d and %d" % [what, things, before, triangles.x, to.size(), after, triangles.y])

func _triangles(mesh: Mesh) -> int:
	var count: int = 0
	for i: int in mesh.get_surface_count():
		@warning_ignore("integer_division")
		count += (mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return count

## Whatever has a script, or is part of something that has, may move or change.
func _stands_still(m: MeshInstance3D, house: Node) -> bool:
	if m.mesh == null or not m.mesh is ArrayMesh or m.skin != null or m.material_override != null or m.material_overlay != null or not m.is_visible_in_tree():
		return false
	var above: Node = m
	while above != house:
		if above.get_script() != null:
			return false
		above = above.get_parent()
	return true

## Why a thing has to be drawn by itself, or nothing.
func _cannot_join(m: MeshInstance3D) -> String:
	for i: int in m.mesh.get_surface_count():
		var mat: Material = m.get_active_material(i)
		if mat == null or mat.next_pass != null or not mat.resource_path.ends_with(".tres"):
			return "a material of its own"
		if mat is ShaderMaterial:
			# These go by where on the thing a point is, which stays the same only for what was built in place.
			var file: String = (mat as ShaderMaterial).shader.resource_path.get_file()
			if file != "wood_floor.gdshader" or not m.global_transform.is_equal_approx(Transform3D.IDENTITY):
				return file
			continue
		var b: BaseMaterial3D = mat as BaseMaterial3D
		if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return "clear"
		if b.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or b.grow or b.uv1_triplanar and not b.uv1_world_triplanar:
			return "goes by the thing"
	return ""

## The lived-in finish goes by where on the thing a point is too. From far off it doesn't matter.
func _looks_lived_in(m: MeshInstance3D) -> bool:
	for i: int in m.mesh.get_surface_count():
		if Finish.KINDS.has(m.get_active_material(i).resource_path.get_file().get_basename()):
			return true
	return false

## Whether its shadow is that of its plain shape. Glass and flames cast none, and can be left out of it.
func _keeps_its_shape(m: MeshInstance3D) -> bool:
	for i: int in m.mesh.get_surface_count():
		var mat: Material = m.get_active_material(i)
		if mat is ShaderMaterial and not _casts(mat) and not (mat as ShaderMaterial).shader.code.contains("shadows_disabled"):
			return false
		if mat is BaseMaterial3D and not (mat as BaseMaterial3D).transparency in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA]:
			return false
	return true

func _casts(mat: Material) -> bool:
	if mat is ShaderMaterial:
		return (mat as ShaderMaterial).shader.resource_path.get_file() in ["wood_floor.gdshader", "damp.gdshader", "pool_tile.gdshader"]
	return mat == null or (mat as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED

## One mesh of some things, in the world's own space, with a surface for each material.
func _join(things: Array, plainer: float) -> ArrayMesh:
	var by: Dictionary[Array, Array] = {}
	# Stored the way one of the things is that it is made from, or the driver has to make its material ready once more.
	var small: Dictionary[Array, int] = {}
	for m: MeshInstance3D in things:
		var at: Transform3D = m.global_transform
		var size: float = at.basis.get_scale().abs()[at.basis.get_scale().abs().max_axis_index()]
		for i: int in m.mesh.get_surface_count():
			var a: Array = m.mesh.surface_get_arrays(i)
			if plainer > 0.0:
				a = MeshParts.only_used(a, MeshParts.plainer(m.mesh, i, plainer / size))
			if (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
				continue
			MeshParts.move(a, at)
			var has: int = 0
			for kind: int in Mesh.ARRAY_INDEX:
				has |= (1 << kind) if a[kind] != null else 0
			var key: Array = [m.get_active_material(i), has]
			small[key] = small.get(key, 0) | (m.mesh as ArrayMesh).surface_get_format(i) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
			if not by.has(key):
				by[key] = a
				continue
			var to: Array = by[key]
			var first: int = (to[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			for kind: int in Mesh.ARRAY_INDEX:
				if a[kind] != null:
					var both: Variant = to[kind]
					both.append_array(a[kind])
					to[kind] = both
			var index: PackedInt32Array = to[Mesh.ARRAY_INDEX]
			for v: int in a[Mesh.ARRAY_INDEX] as PackedInt32Array:
				index.append(first + v)
			to[Mesh.ARRAY_INDEX] = index
	var made: ImporterMesh = ImporterMesh.new()
	for key: Array in by:
		made.add_surface(Mesh.PRIMITIVE_TRIANGLES, by[key], [], {}, key[0], "", small[key])
	# Plainer versions for further off, as the importer makes them.
	made.generate_lods(25.0, 60.0, [])
	return made.get_mesh()

## The shape some things cast their shadow with: only points, those in the same place joined.
func _shade(things: Array) -> ArrayMesh:
	var sides: Dictionary[bool, Array] = {}
	for m: MeshInstance3D in things:
		for i: int in m.mesh.get_surface_count():
			var mat: Material = m.get_active_material(i)
			if not _casts(mat):
				continue
			var both: bool = mat is BaseMaterial3D and (mat as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED
			if not sides.has(both):
				var none: Dictionary[Vector3i, int] = {}
				sides[both] = [PackedVector3Array(), PackedInt32Array(), none]
			var a: Array = m.mesh.surface_get_arrays(i)
			MeshParts.move(a, m.global_transform)
			var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var to: PackedVector3Array = sides[both][0]
			var index: PackedInt32Array = sides[both][1]
			var known: Dictionary[Vector3i, int] = sides[both][2]
			for v: int in a[Mesh.ARRAY_INDEX] as PackedInt32Array:
				var spot: Vector3i = Vector3i((points[v] / WELD).round())
				if not known.has(spot):
					known[spot] = to.size()
					to.append(points[v])
				index.append(known[spot])
			sides[both][0] = to
			sides[both][1] = index
	var made: ImporterMesh = ImporterMesh.new()
	for both: bool in sides:
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = sides[both][0]
		a[Mesh.ARRAY_INDEX] = sides[both][1]
		var mat: StandardMaterial3D = null
		if both:
			mat = StandardMaterial3D.new()
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		made.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, mat)
	made.generate_lods(25.0, 60.0, [])
	return made.get_mesh()
