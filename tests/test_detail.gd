extends TestCase
## How much is drawn of her, and for her: the Simple and Full versions, her shadow, and the furniture's.

var place: Node3D
var player: Player
var her: Person

func _house() -> void:
	Settings.set_preset(Settings.Preset.BALANCED)
	if place == null:
		place = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		get_tree().root.add_child.call_deferred(place)
		await frames(4)
		player = place.get_node(^"Player") as Player
		her = player.person
	InputRouter.clear_simulation()
	await frames(30)

func _put(at: Vector3, yaw: float) -> void:
	player.teleport(at, yaw)
	await frames(40)

func test_each_preset_draws_her() -> void:
	await _house()
	var simple: Array[Settings.Preset] = [Settings.Preset.PERFORMANCE, Settings.Preset.MOBILE]
	for i: int in Settings.PRESETS.size():
		var name_: String = Settings.PRESET_NAMES[i]
		Settings.set_preset(i as Settings.Preset)
		await _put(Vector3(0.6, 0.62, -3.0), 0.8)
		check(her.simple == simple.has(i), "%s: she is the %s version" % [name_, "Simple" if her.simple else "Full"])
		for part: String in ["Skin", "Eye", "Mouth", "Lash", "Jumper", "Jeans", "Boots", "Scalp", "Tie", "Hair"]:
			var m: MeshInstance3D = her.find_children(part, "MeshInstance3D", true, false)[0] as MeshInstance3D
			check(m.is_visible_in_tree(), "%s: her %s isn't drawn" % [name_, part])
			check(m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s: her %s casts a shadow of its own" % [name_, part])
			for s: int in m.mesh.get_surface_count():
				check(m.get_active_material(s) != null, "%s: her %s has no material" % [name_, part])
		var tear: MeshInstance3D = her.find_children("Tear", "MeshInstance3D", true, false)[0] as MeshInstance3D
		check(tear.visible != her.simple, "%s: the wet of her eyes" % name_)
		var patches: Array[Node] = her.find_children("*", "Decal", true, false)
		check(patches.size() == 2, "%d patches of shade" % patches.size())
		for d: Node in patches:
			var on: bool = (d as Decal).is_visible_in_tree()
			check(on == her.simple, "%s: the shade under her feet is %s" % [name_, "there" if on else "missing"])
			if on:
				var top: float = (d as Decal).global_position.y + (d as Decal).size.y * 0.5
				check(top > 0.6 and top < 0.68, "%s: the shade under her feet reaches %.2f m, and the floor is at 0.60" % [name_, top])
	Settings.set_preset(Settings.Preset.BALANCED)

## Her shadow follows whenever it would show, and otherwise leaves the lamps alone.
func test_her_shadow_stays_with_her() -> void:
	await _house()
	await _put(Vector3(0.6, 0.62, -3.0), 0.8)
	var shadow: PersonShadow = her.shadow
	InputRouter.sim_move = Vector2(0.3, 1.0)
	var worst: float = 0.0
	for i: int in 90:
		await frames(1)
		worst = maxf(worst, _behind())
	InputRouter.sim_move = Vector2.ZERO
	check(worst < 0.0055 and _tail < 0.022, "walking, her shadow was %.1f cm behind her at her %s, %.1f at her ponytail" % [worst * 100.0, _which, _tail * 100.0])
	player.sit(place.get_node(^"Cottage/Seat5") as Seat)
	check(await until(func() -> bool: return her.is_sat(), 500), "she never sat")
	await frames(240)
	var before: int = shadow.follows
	worst = 0.0
	_most = 0.0
	_tail = 0.0
	for i: int in 480:
		await frames(1)
		worst = maxf(worst, _behind())
	check(worst < 0.0055 and _tail < 0.022, "sitting, her shadow was %.1f cm behind her at her %s, %.1f at her ponytail" % [worst * 100.0, _which, _tail * 100.0])
	var often: float = (shadow.follows - before) / 8.0
	check(often < 25.0, "sitting still, her shadow moved %.0f times a second" % often)
	print("     sitting, her shadow followed %.1f times a second" % often)

var _tail: float = 0.0
var _most: float = 0.0
var _which: String = ""

## How far her shadow is behind her, but for her ponytail, which goes in _tail.
func _behind() -> float:
	var worst: float = 0.0
	for i: int in her.body.skeleton.get_bone_count():
		var real: Vector3 = her.body.skeleton.global_transform * her.body.skeleton.get_bone_global_pose(i).origin
		var off: float = real.distance_to(her.shadow.global_transform * her.shadow.get_bone_global_pose(i).origin)
		if her.body.skeleton.get_bone_name(i).begins_with("tail"):
			_tail = maxf(_tail, off)
		elif off > worst:
			worst = off
			if off > _most:
				_most = off
				_which = her.body.skeleton.get_bone_name(i)
	return worst

## The furniture's joined shadows are baked: they have to match the furniture as it stands.
func test_furniture_shadows_match_the_furniture() -> void:
	await _house()
	var all: FurnitureShadows = load(FurnitureShadows.PATH) as FurnitureShadows
	for house: String in ["Cottage", "Annex"]:
		var root: Node3D = place.get_node(house) as Node3D
		var things: Dictionary = all.things[house]
		check(things.size() > 30, "%s: only %d things have a joined shadow" % [house, things.size()])
		var filled: AABB = AABB()
		for path: NodePath in things:
			var m: MeshInstance3D = root.get_node_or_null(path) as MeshInstance3D
			check(m != null, "%s/%s is gone: run tools/bake_shadows.tscn" % [house, path])
			if m == null:
				continue
			check(m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s/%s casts its shadow twice" % [house, path])
			var box: AABB = root.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
			var was: AABB = things[path]
			check(box.position.distance_to(was.position) < 0.002 and box.end.distance_to(was.end) < 0.002, "%s/%s has moved: run tools/bake_shadows.tscn" % [house, path])
			filled = box if not filled.has_volume() else filled.merge(box)
		var shapes: Array[Node] = root.find_children("FurnitureShadow*", "MeshInstance3D", false, false)
		check(shapes.size() == (all.shapes[house] as Array).size() and shapes.size() < 24, "%s: %d joined shadows" % [house, shapes.size()])
		for n: Node in shapes:
			var s: MeshInstance3D = n as MeshInstance3D
			check(s.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and s.layers == 4, "%s: a joined shadow can be seen" % house)
			check(filled.grow(0.01).encloses(s.mesh.get_aabb()), "%s: a joined shadow is bigger than the furniture" % house)

func test_doors_open_clear_of_the_walls() -> void:
	await _house()
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for n: Node in get_tree().get_nodes_in_group(&"doors"):
		var d: Door = n as Door
		if not d.is_open:
			d.interact(player)
			await frames(70)
		for side: float in [-0.6, 0.6]:
			var hold: Dictionary = d.hold(d.global_transform * Vector3(0.7, 1.0, side))
			var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
			var ball: SphereShape3D = SphereShape3D.new()
			ball.radius = 0.03
			q.shape = ball
			q.transform.origin = Contacts.middle_of(hold)
			q.exclude = [d.get_rid(), player.get_rid()]
			var hits: Array[Dictionary] = space.intersect_shape(q, 4)
			check(hits.is_empty(), "%s: open, a knob is inside %s" % [d.name, (hits[0]["collider"] as Node).name if not hits.is_empty() else ""])
