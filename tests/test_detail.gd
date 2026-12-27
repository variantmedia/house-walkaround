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
		check(her.find_children("*", "Decal", true, false).is_empty(), "%s: a decal touches her, which spoils her light on the Mobile renderer" % name_)
		for p: MeshInstance3D in (her.get_node(^"FootShade") as FootShade).patches:
			var on: bool = p.is_visible_in_tree()
			check(on == her.simple, "%s: the shade under her feet is %s" % [name_, "there" if on else "missing"])
			if on:
				check(absf(p.global_position.y - 0.604) < 0.003, "%s: the shade under her feet is at %.3f m, and the floor at 0.600" % [name_, p.global_position.y])
	Settings.set_preset(Settings.Preset.BALANCED)

## Her shadow follows whenever it would show, and otherwise leaves the lamps alone.
func test_her_shadow_stays_with_her() -> void:
	await _house()
	await _put(Vector3(0.6, 0.62, -3.0), 0.8)
	var shadow: PersonShadow = her.shadow
	var points: int = 0
	for c: Node in shadow.get_children():
		points += (c as MeshInstance3D).mesh.surface_get_array_index_len(0) / 3
	check(points > 20000 and points < 50000, "her shadow is cast by %d triangles: run tools/bake_shadows.tscn" % points)
	check(shadow.get_child_count() == PersonShadow.CASTS.size(), "only %d parts of her cast a shadow" % shadow.get_child_count())
	# Every lamp that draws shadows must see it: those indoors look at one layer only.
	for n: Node in place.find_children("*", "Light3D", true, false):
		var l: Light3D = n as Light3D
		for c: Node in shadow.get_children():
			if l.shadow_enabled:
				check((l.shadow_caster_mask & (c as MeshInstance3D).layers) != 0, "%s casts no shadow of her %s" % [place.get_path_to(l), c.name])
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

## By what is seen, not by the simpler shapes she collides with.
func test_doors_open_clear_of_the_walls() -> void:
	await _house()
	var probe: MeshProbe = MeshProbe.new(place)
	add_child(probe)
	for n: Node in get_tree().get_nodes_in_group(&"doors"):
		var d: Door = n as Door
		if not d.is_open:
			d.interact(player)
			await frames(70)
		for side: float in [-0.6, 0.6]:
			var hold: Dictionary = d.hold(d.global_transform * Vector3(0.7, 1.0, side))
			var knob: Vector3 = Contacts.middle_of(hold)
			var out: Vector3 = d.global_basis * Vector3(0.0, 0.0, signf(side))
			probe.feel(AABB(knob - Vector3.ONE * 0.3, Vector3.ONE * 0.6))
			await frames(2)
			# From the face of the door outward, past the knob.
			var room: float = 0.25
			for at: Vector3 in [Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.08, 0.0), Vector3(0.0, -0.08, 0.0)]:
				var from: Vector3 = knob + at + out * 0.005
				var hit: Dictionary = probe.ray(from, from + out * 0.25)
				while not hit.is_empty() and d.is_ancestor_of((hit["collider"] as Node).get_meta(&"mesh") as Node):
					from = (hit["position"] as Vector3) + out * 0.002
					hit = probe.ray(from, from + out * 0.25)
				if not hit.is_empty():
					room = minf(room, ((hit["position"] as Vector3) - knob).dot(out))
			print("     %s: %.1f cm from the middle of its knob to the wall" % [d.name, room * 100.0])
			check(room > 0.045, "%s: open, a knob is %.1f cm from the wall" % [d.name, room * 100.0])
