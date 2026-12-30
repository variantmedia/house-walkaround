extends Node
## Makes models/touch.res, the house as she feels it, out of the house as you see it: scripts/world/touchable.gd says
## what is in it. Run after the scenes are built, and again when anything has been moved, added or changed:
##   godot --headless --path . res://tools/bake_touch.tscn

const PLACES: PackedStringArray = ["Terrain", "Cottage", "Annex", "Pool", "Garden"]
## Metres along the side of a block.
const BLOCK: float = 3.0
## Points nearer to each other than this become one, and no surface ends up further than about this from where it is drawn.
const FINE: float = 0.0015
## In what is made of very small pieces, such as wicker or coals, this near. A finger can't tell.
const FIDDLY: float = 0.0035
## How far apart the places are from which it asks what she could reach, how far that is, and how high.
const APART: float = 0.30
const REACH: float = 1.15
const HIGH: float = 2.25
## Moving water, light and leaves are nothing to feel. Leaves and curtains get out of her way by themselves.
const NOTHING: Array[String] = ["water", "mist", "steam", "smoke", "flame", "motes", "wisp", "fuzz", "glow", "shadow", "leaf",
	"leaves", "house_soft", "house_hang", "planted", "curtain", "fairy", "bulb", "campfire", "damp", "drink", "liquor", "cocoa", "foam", "stem"]
## Cloth, wool and padding.
const SOFT: Array[String] = ["wool", "linen", "canvas", "quilt", "rug", "leather", "armchair", "sofa", "pillow", "stripe", "jute", "felt"]

var _world: Node3D
## Squares of the ground, by where they are and how high, that she can reach something from.
var _near: Dictionary[Vector2i, PackedFloat32Array] = {}

func _ready() -> void:
	Settings.persist = false
	InputRouter.simulated = true
	Settings.set_preset(Settings.Preset.PERFORMANCE)
	JoinedUp.in_use = false
	_world = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_world)
	for i: int in 4:
		await get_tree().physics_frame
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		(d as Door).shut()
	await get_tree().physics_frame
	_find_places()
	var out: Touchable = Touchable.new()
	var blocks: Dictionary[Array, PackedVector3Array] = {}
	var doors: Dictionary[Array, PackedVector3Array] = {}
	var seen: int = 0
	var kept: int = 0
	for m: MeshInstance3D in meshes(_world):
		var some: bool = false
		var door: Door = _door_of(m)
		for i: int in m.mesh.get_surface_count():
			var name_: String = _what(m, i)
			if NOTHING.any(func(w: String) -> bool: return w in name_):
				continue
			var soft: bool = SOFT.any(func(w: String) -> bool: return w in name_)
			var from: Transform3D = m.global_transform if door == null else door.global_transform.affine_inverse() * m.global_transform
			var faces: PackedVector3Array = _plainer(m, i, from)
			@warning_ignore("integer_division")
			seen += faces.size() / 3
			for k: int in range(0, faces.size(), 3):
				if door != null:
					_append(doors, [_world.get_path_to(door), soft], faces, k)
				elif _in_reach(faces[k], faces[k + 1], faces[k + 2]):
					_append(blocks, [Vector3i(((faces[k] + faces[k + 1] + faces[k + 2]) / 3.0 / BLOCK).floor()), soft], faces, k)
				else:
					continue
				some = true
				kept += 1
		if some and door == null:
			out.made_from[_world.get_path_to(m)] = m.global_transform * m.get_aabb()
	for key: Array in blocks:
		var box: AABB = AABB(blocks[key][0], Vector3.ZERO)
		for p: Vector3 in blocks[key]:
			box = box.expand(p)
		out.blocks.append({"box": box, "faces": blocks[key], "soft": key[1]})
	for key: Array in doors:
		out.moving.append({"path": key[0], "faces": doors[key], "soft": key[1]})
	print("touch: %d things, %d of %d triangles, in %d blocks and %d doors" % [out.made_from.size(), kept, seen, out.blocks.size(), out.moving.size()])
	var err: Error = ResourceSaver.save(out, Touchable.PATH, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("touch: " + error_string(err))
	get_tree().quit(0 if err == OK else 1)

## Everything that stands about and is seen. What she can pick up is not among it.
static func meshes(world: Node3D) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for place: String in PLACES:
		for n: Node in world.get_node(place).find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = n as MeshInstance3D
			if m.mesh is ArrayMesh and m.is_visible_in_tree() and m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				out.append(m)
	return out

func _what(m: MeshInstance3D, i: int) -> String:
	var mat: Material = m.get_active_material(i)
	return String(m.name).to_lower() + " " + (mat.resource_path.get_file().to_lower() if mat != null else "")

func _door_of(m: Node) -> Door:
	while m != null and not m is Door:
		m = m.get_parent()
	return m as Door

func _append(all: Dictionary[Array, PackedVector3Array], key: Array, faces: PackedVector3Array, k: int) -> void:
	if not all.has(key):
		all[key] = PackedVector3Array()
	all[key].append_array(faces.slice(k, k + 3))

## A surface as triangles, three points each, without what is too fine to feel.
func _plainer(m: MeshInstance3D, i: int, at: Transform3D) -> PackedVector3Array:
	var a: Array = m.mesh.surface_get_arrays(i)
	if (m.mesh as ArrayMesh).surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
		return PackedVector3Array()
	var points: PackedVector3Array = at * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
	var edges: PackedFloat32Array = PackedFloat32Array()
	for k: int in range(0, index.size(), 3):
		edges.append(points[index[k]].distance_to(points[index[k + 1]]))
	edges.sort()
	@warning_ignore("integer_division")
	var near: float = clampf(edges[edges.size() / 2] * 0.6, FINE, FIDDLY)
	var one: Dictionary[Vector3i, int] = {}
	var fresh: PackedVector3Array = PackedVector3Array()
	var many: PackedInt32Array = PackedInt32Array()
	var to: PackedInt32Array = PackedInt32Array()
	for p: Vector3 in points:
		var key: Vector3i = Vector3i((p / near).round())
		if not one.has(key):
			one[key] = fresh.size()
			fresh.append(Vector3.ZERO)
			many.append(0)
		fresh[one[key]] += p
		many[one[key]] += 1
		to.append(one[key])
	for k: int in fresh.size():
		fresh[k] /= many[k]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box: AABB = AABB(fresh[0], Vector3.ZERO)
	for p: Vector3 in fresh:
		st.add_vertex(p)
		box = box.expand(p)
	var some: PackedInt32Array = PackedInt32Array()
	for k: int in range(0, index.size(), 3):
		var t: Vector3i = Vector3i(to[index[k]], to[index[k + 1]], to[index[k + 2]])
		if t.x != t.y and t.y != t.z and t.z != t.x:
			some.append_array([t.x, t.y, t.z])
	if some.is_empty():
		return PackedVector3Array()
	for k: int in some:
		st.add_index(k)
	var fewer: PackedInt32Array = st.generate_lod(near * 0.6 / maxf(box.get_longest_axis_size(), 0.01), 3)
	var out: PackedVector3Array = PackedVector3Array()
	for k: int in (fewer if not fewer.is_empty() else some):
		out.append(fresh[k])
	return out

# --- What she could reach ----------------------------------------------------------

## Goes everywhere she can go from where she starts, step by step, and to the seats and through the water.
func _find_places() -> void:
	var p: Player = _world.get_node(^"Player") as Player
	var past: Array[RID] = [p.get_rid()]
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		past.append((d as Door).get_rid())
	var ask: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	ask.collision_mask = 1
	ask.exclude = past
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var been: Dictionary[Vector3i, bool] = {}
	var next: Array[Vector3] = [p.global_position]
	for n: Node in _world.find_children("*", "Seat", true, false):
		next.append((n as Seat).eye_position() + Vector3.DOWN * 0.3)
	for w: Node in get_tree().get_nodes_in_group(&"water"):
		next.append((w as Node3D).global_position + Vector3.UP * 0.1)
	var count: int = 0
	while not next.is_empty():
		var at: Vector3 = next.pop_back()
		var square: Vector2i = Vector2i((Vector2(at.x, at.z) / APART).round())
		var middle: Vector3 = Vector3(square.x * APART, at.y, square.y * APART)
		ask.from = middle + Vector3.UP * 0.6
		ask.to = middle + Vector3.DOWN * 2.6
		var hit: Dictionary = space.intersect_ray(ask)
		if hit.is_empty() or (hit["normal"] as Vector3).y < 0.55:
			continue
		middle.y = (hit["position"] as Vector3).y
		var key: Vector3i = Vector3i(square.x, roundi(middle.y / 0.25), square.y)
		if been.has(key):
			continue
		been[key] = true
		count += 1
		_reach_from(key)
		for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			ask.from = middle + Vector3.UP * 0.75
			ask.to = ask.from + way * (APART + 0.12)
			if space.intersect_ray(ask).is_empty():
				next.append(middle + way * APART)
	# And all the way down the slide, which she can't walk.
	for n: Node in _world.find_children("*", "Path3D", true, false):
		if n is Waterslide:
			var slide: Waterslide = n as Waterslide
			for i: int in ceili(slide.length() / APART) + 1:
				var at: Vector3 = slide.rider_position(i * APART)
				_reach_from(Vector3i(roundi(at.x / APART), roundi(at.y / 0.25), roundi(at.z / APART)))
				count += 1
	print("touch: looked from %d places" % count)

## Marks what is within reach of a place: its square, and how high it is in quarters of a metre.
func _reach_from(key: Vector3i) -> void:
	var far: int = ceili(REACH / APART)
	for x: int in range(-far, far + 1):
		for z: int in range(-far, far + 1):
			if Vector2(x, z).length() * APART <= REACH:
				var to: Vector2i = Vector2i(key.x + x, key.z + z)
				var list: PackedFloat32Array = _near.get(to, PackedFloat32Array())
				if not list.has(key.y * 0.25):
					list.append(key.y * 0.25)
					_near[to] = list

func _in_reach(a: Vector3, b: Vector3, c: Vector3) -> bool:
	var low: Vector3 = a.min(b).min(c)
	var high: Vector3 = a.max(b).max(c)
	var from: Vector2i = Vector2i((Vector2(low.x, low.z) / APART).round())
	var to: Vector2i = Vector2i((Vector2(high.x, high.z) / APART).round())
	for x: int in range(from.x, to.x + 1):
		for z: int in range(from.y, to.y + 1):
			for y: float in _near.get(Vector2i(x, z), PackedFloat32Array()):
				if high.y > y - 0.45 and low.y < y + HIGH:
					return true
	return false
