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

## The finer version of her is only there when it is drawn, and she can be changed for it on the spot.
func test_the_finer_her() -> void:
	await _house()
	var parts: Dictionary[String, MeshInstance3D] = {}
	for round_: int in 2:
		Settings.set_preset(Settings.Preset.PERFORMANCE)
		await _put(Vector3(0.6, 0.62, -3.0), 0.8)
		check(not her.look.fine and not ResourceLoader.has_cached(PersonLook.FINE), "Performance keeps the finer version of her in memory")
		for m: MeshInstance3D in her.look.meshes:
			parts[m.name] = m
		check(_material(parts["Skin"]) == "person_skin" and _material(parts["Hair"]) == "person_hair", "Performance: she wears %s" % _material(parts["Skin"]))
		check(her.leans.trim == 0.0 and not her.face.fine, "Performance: she leans or looks about as if she were the finer one")
		check(not parts.has("Strands") or not parts["Strands"].visible, "Performance draws single hairs")
		var plain: int = her.look.meshes.size()
		Settings.set_preset(Settings.Preset.HIGH if round_ == 0 else Settings.Preset.BALANCED)
		await frames(20)
		for m: MeshInstance3D in her.look.meshes:
			parts[m.name] = m
		check(her.look.fine and _material(parts["Skin"]) == "person_skinfine" and _material(parts["Hair"]) == "person_hairfine", "High Quality: she wears %s" % _material(parts["Skin"]))
		check(parts["Strands"].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "single hairs cast shadows")
		check(her.look.meshes.size() >= plain and her.look.meshes.size() == 12, "she has %d parts" % her.look.meshes.size())
		check(her.shadow.get_child_count() == PersonShadow.CASTS.size(), "her shadow has %d parts" % her.shadow.get_child_count())
		for c: Node in her.shadow.get_children():
			check((c as MeshInstance3D).mesh.surface_get_material(0) != null or (c as MeshInstance3D).get_surface_override_material(0) != null, "%s has no material" % c.name)
	# Both are hung on the same bones.
	for m: MeshInstance3D in her.look.meshes:
		for i: int in m.skin.get_bind_count():
			check(her.body.skeleton.find_bone(m.skin.get_bind_name(i)) >= 0, "%s hangs on %s, which she hasn't got" % [m.name, m.skin.get_bind_name(i)])
	# A blink still shuts her eyes after the change.
	await until(func() -> bool: return float(her.face.get(&"_blink")) < 0.0, 60)
	her.face.blink()
	var shut: float = 0.0
	for i: int in 30:
		await frames(1)
		shut = maxf(shut, parts["Skin"].get_blend_shape_value(parts["Skin"].find_blend_shape_by_name(&"blink_l")))
	check(shut > 0.95, "she blinked, but only %.2f of the way" % shut)

func _material(m: MeshInstance3D) -> String:
	return m.get_active_material(0).resource_path.get_file().get_basename()

## Single hairs come and go by how large her head is in the picture, not merely by how far off it is, and don't flicker.
func test_detail_goes_by_the_picture() -> void:
	await _house()
	var camera: Camera3D = Camera3D.new()
	place.add_child(camera)
	var look: PersonLook = her.look
	var size: float = get_viewport().get_visible_rect().size.y * get_viewport().scaling_3d_scale
	camera.fov = 40.0
	var to_see: Callable = func(dots: float) -> void:
		camera.global_position = Vector3(0.0, 1.6, PersonLook.HEAD * size / (2.0 * dots * tan(deg_to_rad(camera.fov) * 0.5)))
		look.measure(Vector3(0.0, 1.6, 0.0), camera)
	to_see.call(300.0)
	check(look.strands and look.close and absf(look.tall - 300.0) < 1.0, "close to, she lacks detail (%.0f dots)" % look.tall)
	to_see.call(30.0)
	check(not look.strands and not look.close, "far off, single hairs are still drawn")
	to_see.call(42.0)
	check(not look.strands, "single hairs came back too soon")
	to_see.call(50.0)
	check(look.strands, "single hairs didn't come back")
	to_see.call(42.0)
	check(look.strands, "single hairs went too soon")
	# A longer lens from the same place makes her larger.
	to_see.call(30.0)
	camera.fov = 8.0
	look.measure(Vector3(0.0, 1.6, 0.0), camera)
	check(look.strands and look.close, "through a long lens she lacks detail (%.0f dots)" % look.tall)
	camera.queue_free()

## The background softens only when she is at rest indoors and the view is left alone, and clears as soon as it isn't.
func test_soft_background() -> void:
	await _house()
	var lens: CameraAttributesPractical = player.camera.attributes as CameraAttributesPractical
	await _put(Vector3(0.6, 0.62, -3.0), 0.8)
	check(await until(func() -> bool: return lens.dof_blur_far_enabled and lens.dof_blur_amount > Focus.STANDING * 0.8, 700), "standing still indoors, nothing softened (%.3f)" % lens.dof_blur_amount)
	var depth: float = (her.eyes() - player.camera.global_position).dot(-player.camera.global_basis.z)
	check(lens.dof_blur_far_distance > depth + 0.5, "she is out of focus herself: sharp to %.2f m, and she is at %.2f" % [lens.dof_blur_far_distance, depth])
	check(not lens.dof_blur_near_enabled, "what is in front of her is blurred")
	InputRouter.sim_move = Vector2(0.0, 1.0)
	InputRouter.quiet = 0.0
	await frames(70)
	check(lens.dof_blur_amount < 0.004 or not lens.dof_blur_far_enabled, "walking, the background is still soft (%.3f)" % lens.dof_blur_amount)
	InputRouter.sim_move = Vector2.ZERO
	Settings.set_graphic("focus", false)
	await frames(500)
	check(not lens.dof_blur_far_enabled, "the background softens with the setting off")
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
	# With her hands in her lap: by the fire she may rub them, and then the shadow has every reason to follow.
	her.set(&"_next_seat_habit", INF)
	her.make_comfortable(1, 0)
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
	check(often < 15.0, "sitting still, her shadow moved %.0f times a second" % often)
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

## Looks from somewhere, as when a picture is drawn from there.
func _look_from(camera: Camera3D, at: Vector3, to: Vector3) -> void:
	camera.global_position = at
	camera.look_at(to)
	await frames(1)
	# Without a screen nothing is drawn, so nothing says that it is about to be.
	(place.get_node(^"Director") as GraphicsDirector)._before_drawing()

## From outside, nothing in the cottage is left out that a line through a window or door could reach.
func test_what_the_walls_hide() -> void:
	await _house()
	var director: GraphicsDirector = place.get_node(^"Director") as GraphicsDirector
	var door: Door = place.get_node(^"Cottage/FrontDoor") as Door
	var camera: Camera3D = Camera3D.new()
	place.add_child(camera)
	camera.make_current()
	# Where the view is, and the fewest things it should leave out.
	var places: Dictionary[Vector3, int] = {
		Vector3(4.6, 4.45, 33.5): 50, Vector3(2.7, 2.35, 16.0): 55, Vector3(-0.6, 1.8, 6.2): 55, Vector3(24.6, 1.3, 1.2): 100,
		Vector3(-10.0, 1.65, 5.0): 40, Vector3(-5.4, 1.65, -8.6): 100, Vector3(1.0, 6.5, 4.0): 40, Vector3(8.0, 4.6, -5.0): 60,
	}
	for open: bool in [false, true]:
		door.put(open)
		for at: Vector3 in places:
			await _look_from(camera, at, Vector3(0.0, 2.5, -3.5))
			var lines: Sightlines = director.sightlines
			check(lines != null and lines.left_out >= places[at], "from %s with the door %s only %d things are left out" % [at, "open" if open else "shut", lines.left_out if lines != null else -1])
			if lines == null:
				return
			var through: Array[Sightlines.Opening] = Sightlines.openings.duplicate()
			through.append(Sightlines.doorway if open else Sightlines.panes)
			for m: MeshInstance3D in lines._things:
				if lines.is_left_out(m):
					var box: AABB = m.global_transform * m.get_aabb()
					for i: int in 27:
						@warning_ignore("integer_division")
						var p: Vector3 = box.position + box.size * Vector3(i % 3, i / 3 % 3, i / 9) * 0.5
						check(not _reaches(at, p, through), "%s is left out, and can be seen from %s" % [place.get_path_to(m), at])
	door.put(false)
	for n: Node in place.find_children("*", "GeometryInstance3D", true, false):
		check((n as GeometryInstance3D).layers & camera.cull_mask != 0, "%s is on no layer that the camera sees" % place.get_path_to(n))
	# What is left out is not seen, and is still lit by the lamps of its room.
	var left: int = Sightlines.unseen(Sightlines.INDOOR | 1 << LightZones.FIRST_BIT)
	check(left & camera.cull_mask == 0 and left & (1 << LightZones.FIRST_BIT) != 0, "left out, a thing has the wrong layers")
	# Indoors everything is there, on the first picture after coming in.
	await _look_from(camera, Vector3(0.6, 2.2, -3.0), Vector3(2.0, 1.5, -5.0))
	check(director.sightlines.left_out == 0, "%d things are missing indoors" % director.sightlines.left_out)
	for l: Node in place.get_node(^"Cottage").find_children("*", "Light3D", true, false):
		var mask: int = (l as Light3D).shadow_caster_mask
		check(mask & Sightlines.INDOOR == 0 or mask & Sightlines.UNSEEN != 0, "%s loses the shadows of what is left out" % l.name)
		mask = (l as Light3D).light_cull_mask
		check(mask & Sightlines.INDOOR == 0 or mask & Sightlines.UNSEEN != 0, "%s doesn't light what is left out" % l.name)
	player.camera.make_current()
	camera.queue_free()

## Whether a straight line from outside to a point in the cottage goes through an opening, and not through the attic floor.
func _reaches(at: Vector3, p: Vector3, through: Array[Sightlines.Opening]) -> bool:
	for o: Sightlines.Opening in through:
		if (at[o.axis] - o.wall) * o.side <= 0.0:
			continue
		var c: Vector3 = at.lerp(p, (o.wall - at[o.axis]) / (p[o.axis] - at[o.axis]))
		if c[2 - o.axis] < o.from.x or c[2 - o.axis] > o.to.x or c.y < o.from.y or c.y > o.to.y:
			continue
		if (c.y > Sightlines.FLOOR) == (p.y > Sightlines.FLOOR):
			return true
		var f: Vector3 = c.lerp(p, (Sightlines.FLOOR - c.y) / (p.y - c.y))
		if Sightlines.WELL.has_point(Vector2(f.x, f.z)):
			return true
	return false

## What never moves is drawn joined, from a file: it has to match things as they stand.
func test_joined_pieces_match_the_house() -> void:
	await _house()
	var all: Joined = load(Joined.PATH) as Joined
	check(all.drawn.size() > 150 and all.cast.size() > 150, "only %d things are drawn joined, and %d cast joined shadows" % [all.drawn.size(), all.cast.size()])
	var made: Dictionary[NodePath, AABB] = {}
	var made_from: Array = [all.drawn, all.cast]
	for one: Dictionary in all.distant:
		made_from.append(one["things"])
	for boxes: Dictionary in made_from:
		made.merge(boxes)
	for path: NodePath in made:
		var m: MeshInstance3D = place.get_node_or_null(path) as MeshInstance3D
		check(m != null, "%s is gone: run tools/bake_joined.tscn" % path)
		if m == null:
			continue
		var box: AABB = m.global_transform * m.get_aabb()
		check(box.position.distance_to(made[path].position) < 0.002 and box.end.distance_to(made[path].end) < 0.002, "%s has moved: run tools/bake_joined.tscn" % path)
		var above: Node = m
		while above != place.get_node(String(path.get_name(0)) as NodePath):
			check(above.get_script() == null, "%s may move, and is drawn joined" % path)
			above = above.get_parent()
	check(all.distant.size() >= 8, "the furniture is joined across storeys")
	# Joined, they fill what they filled apart.
	for one: Dictionary in all.distant:
		var box: AABB = (one["mesh"] as Mesh).get_aabb()
		check((one["box"] as AABB).grow(0.01).encloses(box) and box.grow(0.05).encloses(one["box"]), "the furniture of %s is another size joined" % one["house"])
	var pieces: int = 0
	for one: Dictionary in all.always + all.distant + all.shadows:
		pieces += (one["mesh"] as Mesh).get_surface_count()
	check(pieces < 300, "%d joined surfaces" % pieces)

## From far off a storey's furniture is drawn joined, and from near or inside apart; never both, and never neither.
func test_joined_furniture_comes_and_goes() -> void:
	await _house()
	var director: GraphicsDirector = place.get_node(^"Director") as GraphicsDirector
	var camera: Camera3D = Camera3D.new()
	place.add_child(camera)
	camera.make_current()
	await _look_from(camera, Vector3(2.7, 2.35, 16.0), Vector3(2.7, 2.35, 0.0))
	var up: JoinedUp = director.joined
	var lines: Sightlines = director.sightlines
	check(camera.cull_mask & JoinedUp.FAR != 0, "the camera doesn't see the joined furniture")
	check(up.storeys.filter(func(s: JoinedUp.Storey) -> bool: return s.on).size() >= 4, "from the front hardly any furniture is joined")
	for at: Vector3 in [Vector3(2.7, 2.35, 16.0), Vector3(-1.9, 2.25, -0.9), Vector3(24.6, 1.3, 1.2), Vector3(7.0, 4.6, -5.0), Vector3(3.0, 1.6, 9.0)]:
		await _look_from(camera, at, Vector3(2.0, 2.0, -3.5))
		for s: JoinedUp.Storey in up.storeys:
			check(not s.on or at.distance_to(at.clamp(s.box.position, s.box.end)) > JoinedUp.AWAY - JoinedUp.BACK, "from %s furniture close by is drawn joined" % at)
			for m: MeshInstance3D in s.things:
				check(lines._stood_in.has(m) == s.on, "from %s, %s is drawn twice or not at all" % [at, place.get_path_to(m)])
	for n: Node in place.find_children("*", "Light3D", true, false):
		var mask: int = (n as Light3D).light_cull_mask
		check(mask & Sightlines.INDOOR == 0 or mask & JoinedUp.FAR != 0, "%s doesn't light the joined furniture" % place.get_path_to(n))
	# The paint is the same as on what it stands for, on every preset.
	var paint: Material = load("res://materials/paint.tres") as Material
	check(director._finish.worn(paint) != paint, "the joined walls have the plain paint")
	Settings.set_preset(Settings.Preset.PERFORMANCE)
	Settings.commit()
	check(director._finish.worn(paint) == paint, "the joined walls keep the lived-in paint")
	Settings.set_preset(Settings.Preset.BALANCED)
	Settings.commit()
	player.camera.make_current()
	camera.queue_free()
