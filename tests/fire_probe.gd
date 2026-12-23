extends SceneTree
## Dev tool: runs the fireplace alone in a dark room and saves frames and numbers.
## godot --path . -s tests/fire_probe.gd -- out=DIR frames=N every=N detail=0..3 view=front|close|side
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var opt: Dictionary = {"out": "user://fire", "frames": "120", "every": "30", "detail": "2", "view": "front"}
	for a: String in OS.get_cmdline_user_args():
		if a.contains("="):
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(opt["out"])
	var settings: Node = root.get_node("Settings")
	settings.set("persist", false)
	(settings.get("graphics") as Dictionary)["fire"] = int(opt["detail"])
	(settings.get("graphics") as Dictionary)["render_scale"] = 1.0
	settings.call("apply_window")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = ((main.get_node("Environment") as WorldEnvironment).environment as Environment).duplicate()
	main.free()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.02, 0.016, 0.014)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1.0, 0.8, 0.6)
	env.environment.ambient_light_energy = 0.10
	env.environment.fog_enabled = false
	root.add_child(env)
	var hearth: Node3D = (load("res://scenes/world/%s.tscn" % opt.get("scene", "hearth")) as PackedScene).instantiate()
	root.add_child(hearth)
	var slab: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(8, 8)
	plane.material = load("res://materials/floorboards.tres")
	slab.mesh = plane
	root.add_child(slab)
	var camera: Camera3D = Camera3D.new()
	camera.near = 0.04
	root.add_child(camera)
	var views: Dictionary = {"pit": [Vector3(-2.3, 1.45, 0.9), Vector3(0, 0.95, 0), 52.0], "pit_close": [Vector3(-1.0, 1.15, 0.45), Vector3(0, 0.5, 0), 50.0], "front": [Vector3(-2.6, 1.15, 0.3), Vector3(0.5, 0.85, 0), 48.0], "close": [Vector3(-0.75, 0.95, 0.35), Vector3(0.45, 0.42, 0.0), 50.0], "side": [Vector3(-1.4, 1.3, 1.5), Vector3(0.5, 0.7, 0), 50.0]}
	var v: Array = views[opt["view"]]
	camera.fov = v[2]
	camera.position = v[0]
	camera.look_at(v[1])
	var n: int = 0
	var sim: Node = hearth.get_node("Sim")
	for i: int in int(opt["frames"]):
		await process_frame
		if i == int(opt.get("stir", "-1")):
			hearth.call("stir")
		if (i + 1) % int(opt["every"]) == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%02d.png" % [opt["out"], opt["view"], n])
			var rd: RenderingDevice = RenderingServer.get_rendering_device()
			var cells: Vector3i = sim.get("_cells")
			var line: String = "%d bark %.2f steps %d blaze %.2f usual %.4f draft %.2f pops %d crackles %d" % [n, Array(hearth.get("_heat")).reduce(func(a: float, b: float) -> float: return a + b) / 64.0, sim.get("steps_run"), hearth.get("blaze"), hearth.get("_usual"), sim.get("draft"), hearth.get("pops_heard"), hearth.get("crackles_heard")]
			for t: String in ([] if opt.has("quiet") else ["fire_texture", "wood_texture", "flow_texture"]):
				var f: PackedFloat32Array = _halves(rd.texture_get_data((sim.get(t) as Texture3DRD).texture_rd_rid, 0))
				var top: PackedFloat32Array = [-9, -9, -9, -9]
				var sum: PackedFloat32Array = [0, 0, 0, 0]
				var many: int = 0
				for c: int in range(0, f.size(), 28):
					if t == "wood_texture" and f[c + 3] < 0.5:
						continue
					many += 1
					for k: int in 4:
						top[k] = maxf(top[k], f[c + k])
						sum[k] += f[c + k]
				line += "\n   %s max %s mean %s" % [t, "%.2f %.2f %.2f %.2f" % Array(top), "%.3f %.3f %.3f %.3f" % [sum[0] / many, sum[1] / many, sum[2] / many, sum[3] / many]]
			print(line)
			n += 1
	quit()

func _halves(bytes: PackedByteArray) -> PackedFloat32Array:
	var f: PackedFloat32Array = PackedFloat32Array()
	f.resize(bytes.size() / 2)
	for i: int in f.size():
		f[i] = bytes.decode_half(i * 2)
	return f
