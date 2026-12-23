extends Node
## Renders the interface: prompt, pause pages, touch controls and debug overlay.
##   godot --path . -- --ui-shots out=/tmp/ui --no-intro

func _ready() -> void:
	Settings.persist = false
	InputRouter.simulated = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	var out: String = "/tmp/ui"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
	DirAccess.make_dir_recursive_absolute(out)
	Settings.set_preset(Settings.Preset.PERFORMANCE)
	var root: Node = get_parent()
	var player: Player = root.get_node("Player") as Player
	for i: int in 20:
		await get_tree().physics_frame
	player.teleport(Vector3(1.4, 0.05, 4.7), -2.3 + 0.0, -0.25)
	# Aim straight at the nearest seat, so the prompt has to appear.
	var seat: Area3D = root.get_node("Garden/Seat") as Area3D
	var target: Vector3 = (seat.get_node("Shape") as Node3D).global_position
	player.teleport(Vector3(target.x - 1.3, 0.05, target.z), 0.0, 0.0)
	for i: int in 4:
		await get_tree().physics_frame
	var eye: Vector3 = get_viewport().get_camera_3d().global_position
	var to: Vector3 = target - eye
	player.teleport(player.global_position, atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	for i: int in 6:
		await get_tree().physics_frame
	print("prompt text: ", (root.get_node("HUD/Prompt") as Label).text)
	await _shot(out + "/prompt.png")
	var menu: CanvasLayer = root.get_node("PauseMenu") as CanvasLayer
	menu.call("open")
	await _shot(out + "/pause.png")
	for page: String in ["Graphics", "Audio", "Controls"]:
		menu.call("_show_page", page)
		await _shot(out + "/pause_%s.png" % page.to_lower())
	menu.call("close")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var touch: CanvasLayer = root.get_node("TouchControls") as CanvasLayer
	touch.show()
	(touch.get_node("Safe/Ring") as Control).position = Vector2(120, 560)
	(root.get_node("DebugOverlay") as CanvasLayer).show()
	await _shot(out + "/touch_debug.png")
	get_tree().quit()

func _shot(path: String) -> void:
	for i: int in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print(path, " ", error_string(get_viewport().get_texture().get_image().save_png(path)))
