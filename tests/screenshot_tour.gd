extends Node
## Renders fixed viewpoints to a folder and quits.
##   godot --path . -- --shots out=/tmp/shots preset=1 only=spawn,pool --no-intro

const VIEWS: Dictionary = {
	"reference": [Vector3(2.7, 2.35, 16.0), Vector3(2.7, 2.35, 0.0), 49.0],
	"spawn": [Vector3(4.6, 4.45, 33.5), Vector3(3.9, 3.4, 20.0), 62.0],
	"front_door": [Vector3(-0.6, 1.8, 6.2), Vector3(0.0, 2.6, 0.0), 62.0],
	"living_room": [Vector3(-1.9, 2.25, -0.9), Vector3(2.2, 1.3, -4.6), 68.0],
	"fireplace": [Vector3(0.75, 1.75, -3.75), Vector3(3.0, 1.45, -4.35), 66.0],
	"fire_close": [Vector3(1.75, 1.45, -3.95), Vector3(3.05, 1.02, -4.3), 58.0],
	"fire_terrace": [Vector3(18.6, 1.65, 4.4), Vector3(23.2, 0.7, 1.6), 74.0],
	"fire_house": [Vector3(24.6, 1.3, 1.2), Vector3(12.0, 1.9, 1.0), 74.0],
	"garden_gate": [Vector3(-7.6, 1.65, 5.6), Vector3(-8.2, 1.0, -1.0), 74.0],
	"kitchen_garden": [Vector3(-8.15, 1.65, -4.0), Vector3(-7.6, 0.7, 1.0), 78.0],
	"swing": [Vector3(-0.9, 2.0, 9.6), Vector3(-5.6, 1.3, 7.8), 70.0],
	"arbor": [Vector3(3.9, 2.8, 23.4), Vector3(2.6, 2.0, 8.0), 66.0],
	"back_walk": [Vector3(-5.4, 1.65, -8.6), Vector3(3.0, 1.0, -9.0), 74.0],
	"slide_garden": [Vector3(14.9, 1.65, -8.4), Vector3(12.0, 1.0, -3.0), 78.0],
	"setts": [Vector3(2.2, 1.5, 13.4), Vector3(1.4, 0.2, 10.2), 60.0],
	"paving_close": [Vector3(17.6, 1.6, 6.0), Vector3(18.6, 0.0, 3.0), 60.0],
	"fire_pit_low": [Vector3(20.4, 1.05, 3.5), Vector3(22.3, 0.95, 2.5), 62.0],
	"fire_near": [Vector3(20.9, 1.35, 3.6), Vector3(22.3, 0.6, 2.5), 60.0],
	"slide_walk": [Vector3(16.2, 1.65, -7.2), Vector3(19.5, 0.8, 1.5), 74.0],
	"aerial": [Vector3(3.0, 24.0, 27.0), Vector3(4.0, 0.0, 2.0), 62.0],
	"aerial_back": [Vector3(3.0, 20.0, -30.0), Vector3(4.0, 0.0, -3.0), 62.0],
	"path_mid": [Vector3(3.4, 1.65, 17.5), Vector3(1.5, 1.6, 2.0), 72.0],
	"porch": [Vector3(-3.4, 1.65, 6.4), Vector3(1.0, 1.3, -0.5), 74.0],
	"deck": [Vector3(5.6, 1.65, 9.6), Vector3(11.0, 0.6, 1.0), 74.0],
	"deck_east": [Vector3(19.5, 1.65, 6.5), Vector3(8.0, 1.5, -2.0), 74.0],
	"side_west": [Vector3(-10.0, 1.65, 5.0), Vector3(-3.5, 1.5, -3.0), 74.0],
	"side_east": [Vector3(17.0, 1.65, -8.0), Vector3(9.0, 1.5, -5.0), 74.0],
	"behind": [Vector3(5.2, 1.75, -12.6), Vector3(9.5, 1.4, -10.6), 74.0],
	"entry": [Vector3(0.0, 2.2, -0.55), Vector3(0.6, 1.5, -5.0), 78.0],
	"fire_left": [Vector3(0.9, 2.1, -5.3), Vector3(3.9, 1.5, -5.7), 74.0],
	"fire_right": [Vector3(1.2, 2.1, -4.6), Vector3(3.9, 1.5, -2.6), 74.0],
	"dining": [Vector3(0.9, 2.2, -3.4), Vector3(-3.0, 1.3, -1.2), 74.0],
	"stairs_wall": [Vector3(0.2, 2.2, -1.2), Vector3(-3.6, 1.7, -4.6), 74.0],
	"from_library": [Vector3(3.2, 2.2, -5.95), Vector3(-1.5, 1.4, -2.6), 78.0],
	"passage": [Vector3(0.7, 2.2, -5.0), Vector3(3.6, 1.6, -5.95), 66.0],
	"daybed": [Vector3(0.9, 2.15, -1.3), Vector3(3.9, 1.5, -2.2), 74.0],
	"hall": [Vector3(0.2, 2.2, -3.4), Vector3(0.3, 1.6, -0.3), 74.0],
	"library_corner": [Vector3(6.6, 1.65, -4.4), Vector3(10.2, 1.0, -7.2), 74.0],
	"lounge": [Vector3(10.0, 4.65, -5.7), Vector3(7.2, 3.7, -7.7), 74.0],
	"attic_corner": [Vector3(-1.2, 5.1, -2.6), Vector3(2.6, 4.2, -4.8), 74.0],
	"attic_back": [Vector3(0.2, 5.1, -1.7), Vector3(0.3, 4.4, -6.0), 78.0],
	"kitchen": [Vector3(1.7, 2.2, -3.2), Vector3(-1.3, 1.4, -6.6), 68.0],
	"attic": [Vector3(1.2, 5.1, -3.7), Vector3(-0.3, 4.5, 0.0), 70.0],
	"library": [Vector3(5.6, 1.65, -3.0), Vector3(8.6, 1.0, -8.0), 70.0],
	"game_room": [Vector3(10.4, 4.65, -3.0), Vector3(6.8, 3.8, -7.4), 72.0],
	"terrace": [Vector3(10.5, 7.7, -8.0), Vector3(7.6, 6.7, -3.4), 72.0],
	"terrace_view": [Vector3(6.2, 7.7, -3.6), Vector3(14.0, 6.9, -9.0), 66.0],
	"pool": [Vector3(4.4, 1.7, 9.4), Vector3(11.0, 0.9, -0.5), 66.0],
	"hot_tub": [Vector3(7.7, 1.5, 4.6), Vector3(5.0, 0.5, 1.6), 62.0],
	"slide": [Vector3(17.6, 2.2, 5.4), Vector3(12.6, 1.7, -2.6), 62.0],
	"mid_slide": [Vector3(14.0, 3.75, -4.75), Vector3(15.9, 2.3, -3.9), 75.0],
	"underwater": [Vector3(15.6, -1.25, 3.0), Vector3(7.5, -1.0, 3.6), 75.0],
	"waterfall": [Vector3(8.6, 0.55, 3.3), Vector3(6.9, 0.05, 1.9), 48.0],
	"slide_exit": [Vector3(10.6, 0.65, 3.4), Vector3(12.1, 0.1, 1.5), 52.0],
	"slide_water": [Vector3(13.6, 2.3, 0.1), Vector3(12.7, 0.9, -1.7), 60.0],
	"tub_edge": [Vector3(4.1, 1.5, 3.7), Vector3(5.2, 0.45, 1.8), 58.0],
	"pool_low": [Vector3(13.6, 0.8, 6.4), Vector3(8.5, -0.1, 1.9), 62.0],
	"sign": [Vector3(0.7, 1.65, 6.0), Vector3(1.5, 0.95, 2.95), 50.0],
	"side_door": [Vector3(7.2, 1.6, -4.6), Vector3(4.25, 1.3, -5.9), 66.0],
	"attic_stairs": [Vector3(-1.4, 5.1, -4.4), Vector3(-3.6, 3.6, -3.4), 72.0],
	"night_sky": [Vector3(9.0, 7.7, -7.5), Vector3(15.0, 9.6, -19.0), 62.0],
	"forest_path": [Vector3(5.0, 4.0, 26.0), Vector3(2.0, 2.2, 8.0), 62.0],
}

func _ready() -> void:
	Settings.persist = false
	InputRouter.simulated = true
	var out: String = "user://shots"
	var only: PackedStringArray = PackedStringArray()
	var preset: int = Settings.Preset.HIGH
	var settle: int = 24
	var stir: int = -1
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
		elif a.begins_with("only="):
			only = a.trim_prefix("only=").split(",")
		elif a.begins_with("preset="):
			preset = int(a.trim_prefix("preset="))
		elif a.begins_with("stir="):
			# Poke the fires this many frames before the picture
			stir = int(a.trim_prefix("stir="))
		elif a.begins_with("settle="):
			settle = int(a.trim_prefix("settle="))
	DirAccess.make_dir_recursive_absolute(out)
	Settings.set_preset(preset as Settings.Preset)
	Settings.graphics["render_scale"] = 1.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("fire="):
			Settings.graphics["fire"] = int(a.trim_prefix("fire="))
	Settings.commit()
	for layer: Node in get_parent().find_children("*", "CanvasLayer", false):
		(layer as CanvasLayer).hide()
	var camera: Camera3D = Camera3D.new()
	camera.near = 0.04
	camera.far = 4000.0
	add_child(camera)
	camera.make_current()
	for view: String in VIEWS:
		if not only.is_empty() and not only.has(view):
			continue
		var v: Array = VIEWS[view]
		camera.fov = v[2]
		camera.global_position = v[0]
		camera.look_at(v[1])
		var began: int = Time.get_ticks_msec()
		for i: int in settle:
			if i == settle - stir:
				for fire: Node in get_parent().find_children("*", "Fireplace", true, false):
					(fire as Fireplace).stir()
			await get_tree().process_frame
			if OS.get_cmdline_user_args().has("--timing"):
				print("  frame %d at %.1f s" % [i, (Time.get_ticks_msec() - began) / 1000.0])
		await RenderingServer.frame_post_draw
		var err: Error = get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, view])
		print("%s: %s, %d draw calls, %.2f M primitives" % [view, error_string(err),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6])
	get_tree().quit()
