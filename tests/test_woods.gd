extends TestCase
## The firs: finer ones on Balanced and High, the plain ones untouched otherwise, and no gap where one gives way to the next.

const CARD: String = "res://models/foliage/fir_turn.glb"

var place: Node3D
var director: GraphicsDirector
var trees: Array[MultiMeshInstance3D] = []
var plain: Dictionary[MultiMeshInstance3D, Mesh] = {}

func _house() -> void:
	if place == null:
		Settings.set_preset(Settings.Preset.PERFORMANCE)
		place = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		get_tree().root.add_child.call_deferred(place)
		await frames(4)
		director = place.get_node(^"Director") as GraphicsDirector
		for n: Node in place.get_node(^"Vegetation").find_children("fir_*", "MultiMeshInstance3D", true, false):
			trees.append(n as MultiMeshInstance3D)
			plain[n as MultiMeshInstance3D] = (n as MultiMeshInstance3D).multimesh.mesh

func _preset(p: Settings.Preset) -> void:
	Settings.set_preset(p)
	# Without a graphics card there is no Forward+ for the director to find, so it is told here.
	director.woods.put_on(get_tree().root, p == Settings.Preset.BALANCED or p == Settings.Preset.HIGH)
	director.woods.reach(float(Settings.graphics["view_distance"]))
	await frames(2)

func _kind(t: MultiMeshInstance3D) -> String:
	return "fir_far" if String(t.name).begins_with("fir_far") else String(t.name).left(5)

func _stand_in(t: MultiMeshInstance3D) -> bool:
	return String(t.name).ends_with("_far")

func test_each_preset_has_its_own_firs() -> void:
	await _house()
	check(trees.size() > 200, "only %d groups of firs found" % trees.size())
	for round_: int in 2:
		for p: Settings.Preset in [Settings.Preset.PERFORMANCE, Settings.Preset.BALANCED, Settings.Preset.MOBILE, Settings.Preset.HIGH]:
			await _preset(p)
			var fine: bool = p == Settings.Preset.BALANCED or p == Settings.Preset.HIGH
			var wrong: int = 0
			for t: MultiMeshInstance3D in trees:
				wrong += 1 if (t.multimesh.mesh == plain[t]) == fine else 0
			check(wrong == 0, "preset %d: %d groups of firs have the wrong model" % [p, wrong])
			var mist: MultiMeshInstance3D = director.woods.mist
			check((mist != null and mist.visible) == fine, "preset %d: the mist in the woods is %s" % [p, "missing" if fine else "there"])
			check(ResourceLoader.has_cached(CARD) == fine or fine, "preset %d keeps the finer firs in memory" % p)
			check(is_equal_approx((load("res://materials/leaf_warm.tres") as ShaderMaterial).get_shader_parameter(&"brightness"), 1.25 if fine else 0.95), "preset %d: the oak leaves" % p)

func test_the_plain_ranges_come_back() -> void:
	await _house()
	await _preset(Settings.Preset.PERFORMANCE)
	var was: Dictionary[MultiMeshInstance3D, Vector2] = {}
	for t: MultiMeshInstance3D in trees:
		was[t] = Vector2(t.visibility_range_begin, t.visibility_range_end)
	await _preset(Settings.Preset.HIGH)
	await _preset(Settings.Preset.PERFORMANCE)
	for t: MultiMeshInstance3D in trees:
		check(was[t].is_equal_approx(Vector2(t.visibility_range_begin, t.visibility_range_end)), "%s is drawn from %.0f to %.0f m, not as before" % [t.name, t.visibility_range_begin, t.visibility_range_end])

## Each tree gives way to itself: the same kind, in the same places, with both there for the whole of the change.
func test_no_gap_where_a_card_takes_over() -> void:
	await _house()
	for p: Settings.Preset in [Settings.Preset.BALANCED, Settings.Preset.HIGH]:
		await _preset(p)
		var swap: Vector2 = Woods.SWAP * float(Settings.graphics["view_distance"])
		for t: MultiMeshInstance3D in trees:
			var kind: String = _kind(t)
			if kind == "fir_far":
				check(t.get_instance_shader_parameter(&"kind") == -1.0, "%s doesn't pick its own trees" % t.name)
				continue
			if not _stand_in(t):
				continue
			var near: MultiMeshInstance3D = t.get_parent().get_node(String(t.name).trim_suffix("_far")) as MultiMeshInstance3D
			check(t.get_instance_shader_parameter(&"kind") == float(Woods.NEAR.find(kind)), "%s stands in for another kind of tree" % t.name)
			check(near.multimesh.instance_count == t.multimesh.instance_count, "%s has a different number of trees" % t.name)
			# A chunk is judged by its middle, and a tree can stand this far from it.
			var spread: float = 0.0
			var middle: Vector3 = Vector3.ZERO
			var box: AABB = AABB(near.global_transform * Woods.roots(near.multimesh)[0], Vector3.ZERO)
			for root: Vector3 in Woods.roots(near.multimesh):
				box = box.expand(near.global_transform * root)
			middle = box.get_center()
			for root: Vector3 in Woods.roots(near.multimesh):
				var at: Vector3 = near.global_transform * root
				spread = maxf(spread, Vector2(at.x - middle.x, at.z - middle.z).length())
			check(near.visibility_range_end >= swap.y + spread or near.visibility_range_end == 0.0, "%s can vanish at %.0f m with a tree still %.0f m away" % [near.name, near.visibility_range_end, swap.y])
			check(t.visibility_range_begin <= maxf(swap.x - spread, 0.0), "%s only appears at %.0f m" % [t.name, t.visibility_range_begin])

## Mist lies among the firs, not over the house, the path or the terrace.
func test_mist_keeps_to_the_woods() -> void:
	await _house()
	await _preset(Settings.Preset.BALANCED)
	var banks: PackedVector3Array = Woods.roots(director.woods.mist.multimesh)
	check(banks.size() >= 8 and banks.size() <= 60, "%d banks of mist" % banks.size())
	for at: Vector3 in banks:
		check(not (at.x > -6.0 and at.x < 20.0 and at.z > -9.0 and at.z < 16.0), "a bank of mist by the house, at %.0f, %.0f" % [at.x, at.z])

## The cards are as wide and tall as the models they were painted from.
func test_cards_fit_their_trees() -> void:
	var card: ShaderMaterial = load("res://materials/fir_turn.tres") as ShaderMaterial
	var heights: PackedFloat32Array = [15.0, 11.0, 7.0, 13.0]
	var names: PackedStringArray = ["fir_a", "fir_b", "fir_c", "fir_d"]
	for i: int in 4:
		var scene: Node = (load("res://models/foliage/%s_fine.glb" % names[i]) as PackedScene).instantiate()
		var box: AABB = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.get_aabb()
		scene.free()
		var tall: float = (card.get_shader_parameter(&"tall") as Vector4)[i] * heights[i]
		var wide: float = (card.get_shader_parameter(&"wide") as Vector4)[i] * heights[i]
		check(absf(tall / 1.01 - box.end.y) < 0.03, "%s is %.2f m tall and its card %.2f m" % [names[i], box.end.y, tall / 1.01])
		check(wide >= maxf(box.size.x, box.size.z) and wide < maxf(box.size.x, box.size.z) * 1.5, "%s is %.2f m wide and its card %.2f m" % [names[i], box.size.x, wide])

## A stand of far trees is a mix, not one tree over and over.
func test_far_trees_differ() -> void:
	await _house()
	var seen: Dictionary[int, int] = {}
	for t: MultiMeshInstance3D in trees:
		if _kind(t) == "fir_far":
			var all: PackedFloat32Array = t.multimesh.buffer
			@warning_ignore("integer_division")
			var each: int = all.size() / t.multimesh.instance_count
			for i: int in t.multimesh.instance_count:
				var r: float = fposmod(all[i * each + 12] * 17.31, 1.0)
				var k: int = 0 if r < 0.40 else (1 if r < 0.72 else (2 if r < 0.90 else 3))
				seen[k] = seen.get(k, 0) + 1
	check(seen.size() == 4, "the far forest has only %d kinds of tree" % seen.size())
	for k: int in seen:
		check(seen[k] > 200, "only %d of the far trees are of kind %d" % [seen[k], k])
