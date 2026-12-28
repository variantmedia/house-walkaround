class_name Woods
extends RefCounted
## Swaps the firs of a scene for finer ones that take the moonlight, and back.
## Near by each is a fuller model. Further off it is a card that turns to face the view and shows that side of the same
## tree. The forest beyond picks from four trees, so no two neighbours are alike. Mist hangs where the firs stand thick.
## It works from the trees it finds, so it does the same for the grounds of any other house. See docs/PROGRESS.md.

const NEAR: PackedStringArray = ["fir_a", "fir_b", "fir_c"]
const FAR: String = "fir_far"
const MODELS: String = "res://models/foliage/%s.glb"
const SWAYING: PackedStringArray = ["res://materials/fir_fine.tres", "res://materials/trunk_pine_fine.tres"]
const CARD: String = "res://materials/fir_turn.tres"
## The leafy trees keep their models. More of the moon comes through their leaves.
const LEAFY: String = "res://materials/leaf_warm.tres"
const LEAFY_LIT: Dictionary[StringName, float] = {&"translucency": 1.5, &"brightness": 1.25}
## Metres over which a near tree gives way to its card, at full view distance.
const SWAP: Vector2 = Vector2(46.0, 54.0)
## Half a chunk of trees from corner to corner: a chunk is shown or hidden whole, by its middle.
const CHUNK: float = 15.0
## A bank of mist over a chunk with at least this many firs.
const THICK: int = 3

var on: bool = false
var mist: MultiMeshInstance3D
var _found: bool = false
# Each multimesh of trees: its node, its own mesh, which tree it is, and whether it is the far version.
var _trees: Array[Array] = []
var _leafy: Dictionary[StringName, Variant] = {}
var _fine: Dictionary[String, Mesh] = {}

func put_on(root: Node, want: bool) -> void:
	if want == on:
		return
	if not _found:
		_find(root)
	on = want
	if on and _fine.is_empty():
		for kind: String in NEAR:
			_fine[kind] = _mesh(kind + "_fine")
		var card: ArrayMesh = _mesh("fir_turn") as ArrayMesh
		# It turns, so it needs room all round to be seen from anywhere.
		card.custom_aabb = AABB(Vector3(-0.4, -0.02, -0.4), Vector3(0.8, 1.3, 0.8))
		_fine[FAR] = card
		if Greenery.current != null:
			for m: String in SWAYING:
				Greenery.current.also(load(m) as ShaderMaterial)
	for t: Array in _trees:
		var at: MultiMeshInstance3D = t[0]
		if not is_instance_valid(at):
			continue
		at.multimesh.mesh = (_fine[FAR] if t[3] else _fine[t[2]]) if on else t[1]
		if t[3]:
			at.set_instance_shader_parameter(&"kind", float(NEAR.find(t[2])))
	if not on:
		_fine.clear() # and their sheets with them
	var leaves: ShaderMaterial = load(LEAFY) as ShaderMaterial
	for key: StringName in LEAFY_LIT:
		if not _leafy.has(key):
			_leafy[key] = leaves.get_shader_parameter(key)
		leaves.set_shader_parameter(key, LEAFY_LIT[key] if on else _leafy[key])
	if on and mist == null:
		_lay_mist()
	if mist != null:
		mist.visible = on

## Call after the view distance has been applied, which sets the ranges the plain trees use.
func reach(view_distance: float) -> void:
	if not on:
		return
	var swap: Vector2 = SWAP * view_distance
	for m: String in SWAYING + PackedStringArray([CARD]):
		(load(m) as ShaderMaterial).set_shader_parameter(&"swap", swap)
	for t: Array in _trees:
		var at: MultiMeshInstance3D = t[0]
		if not is_instance_valid(at) or t[2] == FAR:
			continue
		if t[3]:
			at.visibility_range_begin = maxf(swap.x - CHUNK, 0.0)
		else:
			at.visibility_range_end = swap.y + CHUNK

func _find(root: Node) -> void:
	_found = true
	for n: Node in root.find_children("fir_*", "MultiMeshInstance3D", true, false):
		var at: MultiMeshInstance3D = n as MultiMeshInstance3D
		var kind: String = String(at.name).left(5)
		var far: bool = String(at.name).ends_with("_far")
		if String(at.name).begins_with(FAR):
			kind = FAR
			far = true
		if at.multimesh != null and (kind == FAR or NEAR.has(kind)):
			_trees.append([at, at.multimesh.mesh, kind, far])

## Where each tree of a group stands. Read all at once, which works without a graphics card too.
static func roots(group: MultiMesh) -> PackedVector3Array:
	var all: PackedFloat32Array = group.buffer
	var out: PackedVector3Array = PackedVector3Array()
	@warning_ignore("integer_division")
	var each: int = all.size() / maxi(group.instance_count, 1)
	for i: int in group.instance_count:
		out.append(Vector3(all[i * each + 3], all[i * each + 7], all[i * each + 11]))
	return out

func _lay_mist() -> void:
	var chunks: Dictionary[Vector2i, Array] = {}
	var parent: Node3D = null
	for t: Array in _trees:
		if t[3] or not is_instance_valid(t[0]):
			continue
		var at: MultiMeshInstance3D = t[0]
		parent = at.get_parent() as Node3D
		for root_: Vector3 in roots(at.multimesh):
			var p: Vector3 = at.transform * root_
			var cell: Vector2i = Vector2i(floori(p.x / 14.0), floori(p.z / 14.0))
			if not chunks.has(cell):
				chunks[cell] = []
			chunks[cell].append(p)
	if parent == null:
		return
	var places: Array[Transform3D] = []
	for cell: Vector2i in chunks:
		var trees: Array = chunks[cell]
		if trees.size() < THICK:
			continue
		var middle: Vector3 = Vector3.ZERO
		for p: Vector3 in trees:
			middle += p / trees.size()
		var wide: float = 24.0 + 8.0 * absf(sin(middle.x * 1.7 + middle.z))
		places.append(Transform3D(Basis.from_scale(Vector3(wide, 5.5 + 2.0 * absf(sin(middle.z)), 1.0)), middle + Vector3.UP * 1.6))
	var quad: QuadMesh = QuadMesh.new()
	quad.material = load("res://materials/wood_mist.tres") as Material
	quad.custom_aabb = AABB(Vector3(-0.5, -0.5, -16.0), Vector3(1.0, 1.0, 32.0))
	var all: MultiMesh = MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = quad
	all.instance_count = places.size()
	var numbers: PackedFloat32Array = PackedFloat32Array()
	for t: Transform3D in places:
		for row: int in 3:
			numbers.append_array([t.basis.x[row], t.basis.y[row], t.basis.z[row], t.origin[row]])
	all.buffer = numbers
	mist = MultiMeshInstance3D.new()
	mist.name = "WoodMist"
	mist.multimesh = all
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mist)

func _mesh(model: String) -> Mesh:
	var scene: Node = (load(MODELS % model) as PackedScene).instantiate()
	var mesh: Mesh = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	scene.free()
	return mesh
