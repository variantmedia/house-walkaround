extends SceneTree
## Turns tools/pipeline/build_plants.json into scenes/world/vegetation.scn:
## chunked MultiMeshes with visibility ranges, plus trunk and boulder colliders.
## Run: godot --headless --path . -s tools/bake_vegetation.gd

const CELL: float = 20.0
## species prefix -> [visible distance, casts shadows, thinned by the density setting, collide]
const RULES: Dictionary = {
	"lawn_": [21.0, false, true, false], "lavender_": [48.0, false, false, false], "tall_grass": [40.0, false, true, false],
	"wildflower": [34.0, false, true, false], "periwinkle": [26.0, false, true, false], "fern_": [44.0, false, true, false],
	"rose_": [42.0, false, false, false], "cabbage": [26.0, false, false, false], "sprig_": [70.0, false, false, false], "bush_": [70.0, false, false, false],
	"fir_far": [0.0, false, false, false], "fir_": [58.0, true, false, false], "oak_": [0.0, true, false, false],
	"birchlike": [75.0, true, false, false], "rock_": [90.0, true, false, true], "namaqualand": [0.0, true, false, true],
	"tree_stump": [70.0, true, false, true],
}
const FIR_HEIGHT: Dictionary = {"fir_a": 15.0, "fir_b": 11.0, "fir_c": 7.0}

var _root: Node3D

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/pipeline/build_plants.json"))
	_root = Node3D.new()
	_root.name = "Vegetation"
	_root.set_script(load("res://scripts/world/vegetation.gd"))
	var plants: Dictionary = data["plants"]
	for species: String in plants:
		_species(species, plants[species])
	_trunks(data["trunks"])
	_root.set(&"plants", PackedFloat32Array(data["roots"]))
	var packed: PackedScene = PackedScene.new()
	packed.pack(_root)
	var err: Error = ResourceSaver.save(packed, "res://scenes/world/vegetation.scn", ResourceSaver.FLAG_COMPRESS)
	print("vegetation.scn: ", error_string(err), ", ", _root.get_child_count(), " nodes")
	_root.free()
	quit()

func _rule(species: String) -> Array:
	for prefix: String in RULES:
		if species.begins_with(prefix):
			return RULES[prefix]
	push_error("No rule for " + species)
	return [60.0, false, false, false]

func _mesh(species: String) -> Mesh:
	var path: String = "res://models/foliage/%s.glb" % species
	if not ResourceLoader.exists(path):
		path = "res://models/ph/%s.glb" % species
	var scene: Node = (load(path) as PackedScene).instantiate()
	var found: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh
	scene.free()
	return mesh

func _species(species: String, rows: Array) -> void:
	var rule: Array = _rule(species)
	var mesh: Mesh = _mesh(species)
	var cell: float = 90.0 if species == "fir_far" else CELL
	var chunks: Dictionary = {}
	for row: Array in rows:
		var key: Vector2i = Vector2i(floori(row[3] / cell), floori(row[11] / cell))
		if not chunks.has(key):
			chunks[key] = []
		(chunks[key] as Array).append_array(row)
		if rule[3]:
			_boulder(species, mesh, row)
	for key: Vector2i in chunks:
		var node: MultiMeshInstance3D = _chunk("%s_%d_%d" % [species, key.x, key.y], mesh, PackedFloat32Array(chunks[key]), rule[1])
		if rule[0] > 0.0:
			node.visibility_range_end = rule[0] + cell * 0.5
			node.visibility_range_end_margin = 0.0 if FIR_HEIGHT.has(species) else 6.0
		if rule[2]:
			node.add_to_group(&"thinned", true)
		if species.begins_with("lawn_"):
			node.add_to_group(&"lawn", true)
		if FIR_HEIGHT.has(species):
			_fir_impostors(node, PackedFloat32Array(chunks[key]), FIR_HEIGHT[species])

func _chunk(node_name: String, mesh: Mesh, buffer: PackedFloat32Array, shadows: bool) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	@warning_ignore("integer_division")
	mm.instance_count = buffer.size() / 16
	mm.buffer = buffer
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_root.add_child(node)
	node.owner = _root
	return node

## Distant firs swap to three crossed cards.
func _fir_impostors(near: MultiMeshInstance3D, source: PackedFloat32Array, height: float) -> void:
	var b: PackedFloat32Array = source.duplicate()
	@warning_ignore("integer_division")
	for i: int in b.size() / 16:
		for j: int in [0, 1, 2, 4, 5, 6, 8, 9, 10]:
			b[i * 16 + j] *= height
	var far: MultiMeshInstance3D = _chunk(String(near.name) + "_far", _mesh("fir_far"), b, false)
	# Overlap, so there is never a distance at which neither version draws.
	far.visibility_range_begin = near.visibility_range_end - 10.0

func _boulder(species: String, mesh: Mesh, row: Array) -> void:
	var t: Transform3D = Transform3D(Basis(Vector3(row[0], row[4], row[8]), Vector3(row[1], row[5], row[9]), Vector3(row[2], row[6], row[10])), Vector3(row[3], row[7], row[11]))
	var size: float = mesh.get_aabb().size.y * t.basis.y.length()
	if size < 0.35:
		return
	var points: PackedVector3Array = (mesh.create_convex_shape(true, true) as ConvexPolygonShape3D).points
	for i: int in points.size():
		points[i] = t.basis * points[i]
	var shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	shape.points = points
	_solid(species + "_solid", t.origin, shape)

func _trunks(rows: Array) -> void:
	for row: Array in rows:
		var shape: CylinderShape3D = CylinderShape3D.new()
		shape.radius = row[3]
		shape.height = row[4]
		_solid("Trunk", Vector3(row[0], row[1] + row[4] * 0.5 - 0.3, row[2]), shape)

func _solid(node_name: String, at: Vector3, shape: Shape3D) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = at
	body.set_meta(&"surface", &"stone")
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = shape
	body.add_child(cs)
	_root.add_child(body, true)
	body.owner = _root
	cs.owner = _root
