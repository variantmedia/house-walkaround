extends Node
## Developer check: what each part of the world costs in the reference view.
##   godot --path . -- --audit preset=1 --no-intro
## With only=person it measures nothing but her, which is much quicker; with only=answers, what a dent and wet prints add;
## with only=portrait, what the close look at her by the fire draws.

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
	if OS.get_cmdline_user_args().has("only=answers"):
		await _answers(camera)
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("only=portrait"):
		await _close_look()
		get_tree().quit()
		return
	if OS.get_cmdline_user_args().has("only=person"):
		await _her()
		get_tree().quit()
		return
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
	await _her()
	await _answers(camera)
	get_tree().quit()

## What the close look by the living-room fire draws, against the usual view from the same chair.
func _close_look() -> void:
	var player: Player = get_parent().get_node("Player") as Player
	player.camera.make_current()
	player.sit(get_parent().get_node("Cottage/Seat5") as Seat)
	# Nothing needs drawing while she sits down and the view comes round. Run it with --fixed-fps 60, so that a
	# frame that is slow to draw doesn't use up the wait.
	RenderingServer.render_loop_enabled = false
	for i: int in 420:
		await get_tree().process_frame
	InputRouter.quiet = 0.0
	RenderingServer.render_loop_enabled = true
	print("AUDIT by the fire, the usual view: ", await _measure())
	RenderingServer.render_loop_enabled = false
	InputRouter.quiet = Portrait.WAIT
	for i: int in 720:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	print("AUDIT by the fire, the close look (%.2f of the way): " % player.camera.portrait.mix, await _measure())

## What the person costs, with the view the game gives of her.
func _her() -> void:
	var player: Player = get_parent().get_node("Player") as Player
	var her: Person = player.person
	player.camera.make_current()
	for spot: Array in [["by the front door", Vector3(0.0, 0.3, 2.6), 0.0], ["in the living room", Vector3(0.6, 0.62, -3.0), 0.8]]:
		player.teleport(spot[1], spot[2])
		# Undrawn frames are quick, so run this with --fixed-fps 60.
		RenderingServer.render_loop_enabled = false
		for i: int in 200:
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		await _most(4)
		# Held still, so that only what is asked for here moves her shadow.
		her.set_process(false)
		var still: Vector2 = await _most(3)
		her.shadow.hide()
		var plain: Vector2 = await _most(3)
		her.hide()
		var without: Vector2 = await _most(3)
		her.show()
		her.shadow.show()
		# As if she were walking on the spot, so that every lamp near her draws its shadows on every frame.
		var bone: int = her.shadow.find_bone("spine2")
		var stir: Callable = func() -> void: her.shadow.set_bone_pose_position(bone, her.shadow.get_bone_rest(bone).origin + Vector3.UP * randf() * 0.001)
		get_tree().process_frame.connect(stir)
		var walking: Vector2 = await _most(3)
		get_tree().process_frame.disconnect(stir)
		her.set_process(true)
		print("AUDIT person %s, herself: %d draws, %.2f M" % [spot[0], plain.x - without.x, plain.y - without.y])
		print("AUDIT person %s, whole view: %d draws, %.2f M without her; %d, %.2f M with her still; %d, %.2f M with her moving" % [spot[0], without.x, without.y, still.x, still.y, walking.x, walking.y])

## The dearest of a few frames, once the last change has worked through.
func _most(count: int) -> Vector2:
	var most: Vector2 = Vector2.ZERO
	await _measure()
	for i: int in count:
		await RenderingServer.frame_post_draw
		most = most.max(Vector2(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6))
	return most

## What the house pays to answer her: a dent in the sofa, then as many wet prints as there can be.
func _answers(camera: Camera3D) -> void:
	var player: Player = get_parent().get_node("Player") as Player
	player.person.hide()
	player.person.set_process(false)
	camera.make_current()
	camera.global_position = Vector3(1.6, 1.9, -5.2)
	camera.look_at(Vector3(-0.2, 1.0, -4.3))
	for i: int in 30:
		await get_tree().process_frame
	var plain: Vector2 = await _measure()
	Things.current.hide()
	for i: int in 20:
		await get_tree().process_frame
	var bare: Vector2 = await _measure()
	Things.current.show()
	for i: int in 20:
		await get_tree().process_frame
	plain = await _measure()
	print("AUDIT the mugs, glasses and books in view: %d draws, %.3f M" % [plain.x - bare.x, plain.y - bare.y])
	var seat: Vector3 = (get_parent().get_node("Cottage/Seat3") as Seat).eye_position()
	var from: PackedVector4Array = PackedVector4Array()
	for i: int in 5:
		from.append(Vector4(seat.x, seat.y - 0.6, seat.z, 0.1))
	Cushions.current.press(seat, Vector3.RIGHT, from, from, 0.09, true)
	# Lamps draw their shadows again when the finer cloth comes in, so that moment is counted apart from what follows.
	var swapped: Vector2 = await _measure()
	print("AUDIT a sofa as it is first dented: %d draws, %.3f M" % [swapped.x - plain.x, swapped.y - plain.y])
	for i: int in 20:
		await get_tree().process_frame
	var dented: Vector2 = await _measure()
	print("AUDIT a dented sofa, filling out: %d draws, %.3f M" % [dented.x - plain.x, dented.y - plain.y])
	for i: int in 20:
		from[0].x += 0.001
		Cushions.current.press(seat, Vector3.RIGHT, from, from, 0.09, true)
		await get_tree().process_frame
	Cushions.current.press(seat, Vector3.RIGHT, from, from, 0.09, true)
	await RenderingServer.frame_post_draw
	var sat: float = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("AUDIT a sofa being sat in: %d draws" % (sat - plain.x))
	for i: int in 20:
		await get_tree().process_frame
	dented = await _measure()
	var wet_prints: WetPrints = get_parent().get_node("WetPrints") as WetPrints
	for i: int in WetPrints.MOST:
		@warning_ignore("integer_division")
		wet_prints._lay(Vector3(0.4 + 0.1 * (i % 12), 0.6, -5.6 + 0.12 * (i / 12)), 0.0, WetPrints.SOLE, 1.0, &"wood", Color(0, 0, 0, 1), true)
	for i: int in 20:
		await get_tree().process_frame
	var wet: Vector2 = await _measure()
	print("AUDIT %d wet prints: %d draws, %.3f M" % [WetPrints.MOST, wet.x - dented.x, wet.y - dented.y])

func _measure() -> Vector2:
	for i: int in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return Vector2(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6)
