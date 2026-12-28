extends Node
## Films her walking up from the garden, through the front door and into the living room, in the game's own view.
##   godot --fixed-fps 24 --path . res://tests/walk_in.tscn -- out=/tmp/walk preset=1 size=960x540
## A software renderer runs out of memory on the whole of it: film it in parts with from=0 to=60, from=60 to=120 and so on.
##   ffmpeg -framerate 24 -i /tmp/walk/%04d.png -pix_fmt yuv420p walk.mp4

const WAY: Array[Vector3] = [Vector3(0.9, 0, 6.2), Vector3(0.1, 0, 2.6), Vector3(0, 0, 0.62), Vector3(0.05, 0, -1.3), Vector3(-0.8, 0, -1.65)]

var _shots: int = 0
var _out: String = "user://walk"
var _dry: bool = false
var _from: int = 0
var _to: int = 100000

func _ready() -> void:
	Settings.persist = false
	InputRouter.simulated = true
	var args: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	_out = args.get("out", _out)
	_dry = args.has("dry")
	_from = int(args.get("from", "0"))
	_to = int(args.get("to", "100000"))
	seed(7)
	DirAccess.make_dir_recursive_absolute(_out)
	var size: String = args.get("size", "960x540")
	get_window().size = Vector2i(int(size.get_slice("x", 0)), int(size.get_slice("x", 1)))
	Settings.set_preset(int(args.get("preset", "1")) as Settings.Preset)
	Settings.graphics["max_fps"] = 0
	RenderingServer.render_loop_enabled = false
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	for layer: Node in main.find_children("*", "CanvasLayer", false):
		(layer as CanvasLayer).hide()
	var p: Player = get_tree().get_first_node_in_group(&"player") as Player
	p.teleport(Vector3(2.2, 0.05, 9.4), atan2(1.3, 3.2))
	p.pitch = -0.10
	for i: int in 40:
		await get_tree().process_frame
	if _from == 0 and not _dry:
		RenderingServer.render_loop_enabled = true
		for i: int in 6:
			await get_tree().process_frame
	for k: int in WAY.size():
		for i: int in 200:
			var to: Vector3 = (WAY[k] - p.global_position) * Vector3(1, 0, 1)
			if to.length() < 0.3:
				break
			p.rotation.y = lerp_angle(p.rotation.y, atan2(-to.x, -to.z), 0.14)
			InputRouter.sim_move = Vector2(0, clampf(to.length() * 1.2, 0.5, 1.0) if k == 2 else 1.0)
			await _shot()
		if k == 2:
			InputRouter.sim_move = Vector2.ZERO
			InputRouter.press_interact()
			for i: int in 30:
				p.rotation.y = lerp_angle(p.rotation.y, 0.0, 0.14)
				await _shot()
	InputRouter.sim_move = Vector2.ZERO
	for i: int in 64:
		p.rotation.y = lerp_angle(p.rotation.y, deg_to_rad(-42.0), 0.09)
		await _shot()
	print("WALK %d pictures, ends at %s" % [_shots, p.global_position.snappedf(0.01)])
	get_tree().quit()

func _shot() -> void:
	# A few pictures before the first that is kept, for the smoothing to settle.
	RenderingServer.render_loop_enabled = not _dry and _shots >= _from - 14
	await get_tree().process_frame
	if not _dry and _shots >= _from:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%04d.png" % [_out, _shots])
	_shots += 1
	if _shots >= _to:
		get_tree().quit()
		await get_tree().create_timer(1000.0).timeout
