extends TestCase
## The light goes with her: which lamps cast shadows, how bright the picture is, and that Performance and Mobile are left
## exactly as they were.

var place: Node3D
var p: Player
var director: GraphicsDirector

func before_each() -> void:
	InputRouter.clear_simulation()
	if place == null:
		place = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		get_tree().root.add_child.call_deferred(place)
		await frames(3)
		p = place.get_node(^"Player") as Player
		director = get_tree().get_first_node_in_group(&"graphics_director") as GraphicsDirector
	Settings.set_preset(Settings.Preset.BALANCED)

func _stand(at: Vector3) -> void:
	p.teleport(at, 0.0)
	await frames(150)

func test_shadows_go_where_she_goes() -> void:
	var seen: Array[Array] = []
	for at: Vector3 in [Vector3(-0.9, 0.62, -1.6), Vector3(8.6, 0.05, -4.2), Vector3(2.0, 3.55, -3.0)]:
		await _stand(at)
		var on: Array[Light3D] = director.eyes.casting()
		check(on.size() == int(Settings.graphics["lamp_shadows"]), "%d lamps cast shadows at %s" % [on.size(), at])
		for l: Light3D in on:
			check(l.shadow_enabled and l.global_position.distance_to(at) < 7.0, "%s casts a shadow %.1f m from her" % [l.get_path(), l.global_position.distance_to(at)])
		seen.append(on)
	check(seen[0] != seen[1] and seen[1] != seen[2], "the same lamps cast shadows wherever she is")

func test_eyes_get_used_to_it() -> void:
	await _stand(Vector3(2.6, 0.6, 12.5))
	var out: float = director.eyes.exposure
	await _stand(Vector3(-0.9, 0.62, -1.6))
	var inside: float = director.eyes.exposure
	check(out > 0.9 and out < 1.2, "in the garden the picture is at %.2f" % out)
	check(inside < 0.75, "by the lamps the picture is at %.2f" % inside)
	# All the lamps out at once: it takes a while, and never jumps.
	var lamps: Array[Lamp] = []
	for n: Node in place.find_children("*", "Area3D", true, false):
		if n is Lamp and (n as Lamp).lit:
			lamps.append(n as Lamp)
			(n as Lamp).interact(p)
	var most: float = 0.0
	var was: float = director.eyes.exposure
	for i: int in 240:
		await get_tree().process_frame
		most = maxf(most, absf(director.eyes.exposure - was))
		was = director.eyes.exposure
	check(was > inside + 0.02, "with the lamps out the picture stays at %.2f" % was)
	check(most < 0.012, "the picture's brightness jumped by %.3f in a frame" % most)
	for l: Lamp in lamps:
		l.interact(p)

func test_plain_presets_are_left_alone() -> void:
	var paint: Material = load("res://materials/paint.tres") as Material
	var painted: Mesh = null
	for preset: Settings.Preset in [Settings.Preset.PERFORMANCE, Settings.Preset.BALANCED, Settings.Preset.MOBILE, Settings.Preset.HIGH, Settings.Preset.PERFORMANCE]:
		Settings.set_preset(preset)
		await _stand(Vector3(-0.9, 0.62, -1.6))
		var plain: bool = preset == Settings.Preset.PERFORMANCE or preset == Settings.Preset.MOBILE
		if painted == null:
			for n: Node in place.find_children("*", "MeshInstance3D", true, false):
				var m: Mesh = (n as MeshInstance3D).mesh
				if m != null and m.get_surface_count() > 0 and m.surface_get_material(0) == paint:
					painted = m
					break
			check(painted != null, "nothing in the house is painted")
		if painted != null:
			check((painted.surface_get_material(0) == paint) == plain or not director.forward(), "%s has the wrong paint" % Settings.PRESET_NAMES[preset])
		check(is_equal_approx(director.eyes.exposure, 1.0) == plain, "%s shows the picture at %.2f" % [Settings.PRESET_NAMES[preset], director.eyes.exposure])
		if plain:
			check(director.eyes.casting().is_empty(), "%s has lamp shadows" % Settings.PRESET_NAMES[preset])
			for l: OmniLight3D in director.get(&"_lamps"):
				check(l.omni_attenuation == director.get(&"_lamps")[l] and l.light_size == 0.0, "%s changed a lamp" % Settings.PRESET_NAMES[preset])
	Settings.set_preset(Settings.Preset.BALANCED)

## The fire's light moves with its flames, so its shadows are drawn on every single frame. It once drew every tree beyond
## the walls into them as well, which was more than the rest of the picture put together.
func test_the_hearth_casts_only_the_room() -> void:
	await _stand(Vector3(0.6, 0.62, -3.0))
	var fire: OmniLight3D = place.get_node(^"Cottage/Hearth/Light") as OmniLight3D
	for path: NodePath in [^"Cottage/Hearth/Structure/Logs", ^"Cottage/Hearth/Structure/Masonry", ^"Cottage/Hearth/Structure/Iron", ^"Cottage/Structure/Trim"]:
		var part: MeshInstance3D = place.get_node(path) as MeshInstance3D
		check(part.layers & fire.shadow_caster_mask != 0, "the fire casts no shadow of %s" % path)
		check(part.layers & fire.light_cull_mask != 0, "the fire doesn't light %s" % path)
	for scene: String in ["Vegetation", "Garden", "Terrain", "Pool"]:
		for n: Node in place.get_node(scene).find_children("*", "GeometryInstance3D", true, false):
			var g: GeometryInstance3D = n as GeometryInstance3D
			if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and g.layers & fire.shadow_caster_mask != 0:
				check(false, "the fire indoors casts a shadow of %s" % place.get_path_to(g))
				return
