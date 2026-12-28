extends Node
## Takes the game's own third-person view at fixed places, so that two versions of the picture can be laid side by side.
##   godot --fixed-fps 60 --path . res://tests/looks.tscn -- out=/tmp/looks presets=1,2 only=outside,living size=1280x720
## With set= it tries things out without touching the project, in every picture (several with ;):
##   env.PROPERTY=VALUE of the environment, view.PROPERTY=VALUE of the viewport, moon.PROPERTY=VALUE, probe.PROPERTY=VALUE (every room's), game.KEY=VALUE of Settings.graphics
## lamps=0 puts the lamps out. smooth=1 smooths edges four times over, because the software renderer has no 2x.
## vary=A|B|C takes each picture once for each of several such lists, for comparing them.
## hide=Vegetation,Garden leaves parts of the world out, which draws much faster for looking at a room.
## settle=N draws that many frames before each picture. pan=N keeps N frames while the view turns slowly, to look for shimmer.

## Where she stands, which way she faces, and how far the view has swung round her and tilted, in degrees.
const VIEWS: Dictionary = {
	"outside": [Vector3(2.6, 0.6, 12.5), 8.0, 0.0, -6.0],
	"door": [Vector3(0.0, 0.3, 2.6), 0.0, 0.0, -4.0],
	"living": [Vector3(-0.9, 0.62, -1.6), -40.0, 0.0, -8.0],
	"fire": [Vector3(1.75, 0.62, -4.3), -90.0, 20.0, -8.0],
	"stairs": [Vector3(-3.45, 1.9, -4.6), 180.0, 0.0, -8.0],
	"face_lamp": [Vector3(-0.5, 0.62, -3.9), 60.0, 150.0, -4.0],
	"face_outside": [Vector3(1.8, 0.3, 8.0), 180.0, 165.0, -4.0],
	"library": [Vector3(8.6, 0.05, -4.2), 20.0, 0.0, -8.0],
	"terrace": [Vector3(18.9, 1.0, 4.6), -72.0, 0.0, -2.0],
	"valley": [Vector3(22.6, 1.0, -0.2), -38.0, 0.0, 0.0],
	"garden": [Vector3(-3.0, 1.0, 8.0), 62.0, 0.0, 2.0],
	"woods": [Vector3(4.6, 2.55, 29.5), 5.0, 0.0, -2.0],
}

var _main: Node

func _ready() -> void:
	Settings.persist = false
	InputRouter.simulated = true
	var args: Dictionary = {"out": "user://looks", "presets": "1", "only": ",".join(PackedStringArray(VIEWS.keys())), "size": "1280x720", "settle": "10", "pan": "0"}
	var tries: PackedStringArray = PackedStringArray()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("set="):
			tries = a.trim_prefix("set=").split(";", false)
		elif a.contains("="):
			args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	DirAccess.make_dir_recursive_absolute(args["out"])
	get_window().size = Vector2i(int(String(args["size"]).get_slice("x", 0)), int(String(args["size"]).get_slice("x", 1)))
	RenderingServer.render_loop_enabled = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(_main)
	for part: String in String(args.get("hide", "")).split(",", false):
		(_main.get_node(part) as Node3D).hide()
	for layer: Node in _main.find_children("*", "CanvasLayer", false):
		(layer as CanvasLayer).hide()
	var player: Player = get_tree().get_first_node_in_group(&"player") as Player
	for whims: RandomNumberGenerator in [player.person.get(&"_rng"), player.person.face.get(&"_rng"), player.person.things.get(&"_rng")]:
		whims.seed = 7
	if args.get("lamps", "1") == "0":
		for l: Node in _main.find_children("*", "Area3D", true, false):
			if l is Lamp and (l as Lamp).lit:
				(l as Lamp).interact(player)
		for l: Node in _main.find_children("*Light", "OmniLight3D", true, false):
			if not l.get_parent() is Fireplace:
				(l as Node3D).hide()
	for preset: String in String(args["presets"]).split(","):
		Settings.set_preset(int(preset) as Settings.Preset)
		Settings.graphics["max_fps"] = 0
		for t: String in tries:
			if t.begins_with("game."):
				Settings.graphics[t.get_slice("=", 0).trim_prefix("game.")] = str_to_var(t.get_slice("=", 1))
		if args.has("smooth"):
			Settings.graphics["msaa"] = 2
		Settings.commit()
		for t: String in tries:
			_try(t)
		for view: String in String(args["only"]).split(","):
			var v: Array = VIEWS[view]
			var yaw: float = deg_to_rad(v[1])
			player.teleport(v[0], yaw)
			player.pitch = deg_to_rad(v[3])
			await _frames(40)
			player.rotation.y = yaw + deg_to_rad(v[2])
			await _frames(110)
			InputRouter.quiet = 0.0
			if args.has("vary"):
				await _vary(String(args["vary"]).split("|"), "%s/%s_%s" % [args["out"], view, preset], int(args["settle"]), int(args["pan"]))
				continue
			var began: int = Time.get_ticks_msec()
			RenderingServer.render_loop_enabled = true
			await _frames(int(args["settle"]))
			await RenderingServer.frame_post_draw
			_save("%s/%s_%s.png" % [args["out"], view, preset])
			print("LOOK %s preset %s: %d draws, %.2f M triangles, %.0f MB textures, %.0f MB video, ghost %.2f, light %.2f, exposure %.2f, %.1f s" % [view, preset,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1.0e6,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1.0e6,
				player.person.ghost, _eyes().level, _eyes().exposure, (Time.get_ticks_msec() - began) / 1000.0])
			for i: int in int(args["pan"]):
				player.rotation.y += deg_to_rad(float(args.get("turn", "0.15")))
				# walk=0.1 also carries her that many metres a frame, backwards: what is far comes into view and goes off.
				player.global_position += player.global_basis.z * float(args.get("walk", "0"))
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				_save("%s/%s_%s_%03d.png" % [args["out"], view, preset, i])
			RenderingServer.render_loop_enabled = false
	get_tree().quit()

func _vary(lists: PackedStringArray, to: String, settle: int, pan: int) -> void:
	RenderingServer.render_loop_enabled = true
	for i: int in lists.size():
		for t: String in lists[i].split(";", false):
			_try(t)
		var began: int = Time.get_ticks_msec()
		for f: int in settle:
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			if f == 0:
				print("  first frame %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
		_save("%s_%d.png" % [to, i])
		var player: Player = get_tree().get_first_node_in_group(&"player") as Player
		var yaw: float = player.rotation.y
		for f: int in pan:
			player.rotation.y += deg_to_rad(0.15)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			_save("%s_%d_%03d.png" % [to, i, f])
		player.rotation.y = yaw
		print("LOOK %s_%d [%s]: %.0f MB video, %.1f s" % [to.get_file(), i, lists[i], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1.0e6, (Time.get_ticks_msec() - began) / 1000.0])
	RenderingServer.render_loop_enabled = false

func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame

func _save(path: String) -> void:
	get_viewport().get_texture().get_image().save_png(path)

func _try(what: String) -> void:
	var name_: String = what.get_slice("=", 0)
	var value: Variant = str_to_var(what.get_slice("=", 1))
	var on: Object = null
	match name_.get_slice(".", 0):
		"env":
			on = (_main.get_node(^"Environment") as WorldEnvironment).environment
		"view":
			on = get_viewport()
		"moon":
			on = _main.get_node(^"Moon")
		"firs":
			for m: String in ["fir_fine", "fir_turn", "trunk_pine_fine"]:
				(load("res://materials/%s.tres" % m) as ShaderMaterial).set_shader_parameter(name_.get_slice(".", 1), value)
		"probe":
			for n: Node in _main.find_children("*", "ReflectionProbe", true, false):
				n.set(name_.get_slice(".", 1), value)
	if on != null:
		on.set(name_.get_slice(".", 1), value)

func _eyes() -> Eyes:
	return (get_tree().get_first_node_in_group(&"graphics_director") as GraphicsDirector).eyes
