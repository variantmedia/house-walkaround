extends SceneTree
## Dev tool: runs the pool simulation alone and saves height and foam maps.
## godot --path . -s tests/water_probe.gd -- out=DIR frames=N
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var out: String = "user://probe"
	var frames: int = 60
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
		elif a.begins_with("frames="):
			frames = int(a.trim_prefix("frames="))
	DirAccess.make_dir_recursive_absolute(out)
	var scene: Node = (load("res://scenes/world/pool.tscn") as PackedScene).instantiate()
	for n: String in ["PoolSim", "TubSim"]:
		var sim: Node = scene.get_node(n)
		sim.owner = null
		scene.remove_child(sim)
		root.add_child(sim)
	scene.free()
	for stage: int in 3:
		for n: String in ["PoolSim", "TubSim"]:
			await process_frame
			await RenderingServer.frame_post_draw
			var sim: Node = root.get_node(n)
			var rd: RenderingDevice = RenderingServer.get_rendering_device()
			var size: Vector2i = sim.get("cells")
			var bytes: PackedByteArray = rd.texture_get_data((sim.get("surface_texture") as Texture2DRD).texture_rd_rid, 0)
			var image: Image = Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBAH, bytes)
			var top: float = 0.0
			var foam: float = 0.0
			var view: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
			for y: int in size.y:
				for x: int in size.x:
					var c: Color = image.get_pixel(x, y)
					top = maxf(top, absf(c.r))
					foam = maxf(foam, c.a)
					view.set_pixel(x, y, Color(c.a, clampf(c.r * 12.0 + 0.4, 0.0, 1.0), clampf(c.g * 1.2 + 0.5, 0.0, 1.0)))
			view.save_png("%s/%s_%d.png" % [out, n, stage])
			print("%s stage %d: steps %d, highest %.3f m, foam up to %.2f" % [n, stage, sim.get("steps_run"), top, foam])
		for i: int in frames:
			await process_frame
	quit()
