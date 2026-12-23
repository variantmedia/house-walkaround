extends Node
## Developer check: what each part of the world costs in the reference view.
##   godot --path . -- --audit preset=1 --no-intro

func _ready() -> void:
	Settings.persist = false
	InputRouter.simulated = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("preset="):
			Settings.set_preset(int(a.trim_prefix("preset=")) as Settings.Preset)
	Settings.graphics["render_scale"] = 0.4
	Settings.commit()
	var camera: Camera3D = Camera3D.new()
	camera.fov = 62.0
	camera.far = 4000.0
	add_child(camera)
	camera.global_position = Vector3(2.7, 2.35, 16.0)
	camera.make_current()
	var base: Vector2 = await _measure()
	print("AUDIT everything: %d draws, %.2f M" % [base.x, base.y])
	var world: Node = get_parent()
	var parts: Dictionary = {}
	for n: String in ["Cottage", "Annex", "Pool", "Garden", "Terrain", "Mountains"]:
		parts[n] = [world.get_node(n)]
	for c: Node in world.get_node("Vegetation").get_children():
		var species: String = String(c.name).rstrip("-_0123456789").trim_suffix("_far").rstrip("-_0123456789")
		if c is MultiMeshInstance3D:
			parts.get_or_add("veg " + species, []).append(c)
	parts["moon shadow"] = []
	for part: String in parts:
		if part == "moon shadow":
			(world.get_node("Moon") as Light3D).shadow_enabled = false
		for n: Node in parts[part]:
			(n as Node3D).hide()
		var now: Vector2 = await _measure()
		if base.x - now.x > 15 or base.y - now.y > 0.05:
			print("AUDIT %-18s %5d draws  %.2f M" % [part, base.x - now.x, base.y - now.y])
		for n: Node in parts[part]:
			(n as Node3D).show()
	get_tree().quit()

func _measure() -> Vector2:
	for i: int in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return Vector2(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6)
