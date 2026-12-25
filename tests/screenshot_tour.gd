extends Node
## Renders fixed viewpoints to a folder and quits.
##   godot --path . -- --shots out=/tmp/shots preset=1 only=spawn,pool --no-intro
## Leave parts out for speed: hide=Vegetation,Garden
## One view of your own: cam=NAME:x,y,z:x,y,z:FOV (where it stands, where it looks)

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
	"stairs_foot": [Vector3(-1.9, 2.22, -6.05), Vector3(-3.4, 2.35, -3.9), 74.0],
	"stairs_side": [Vector3(-0.95, 2.22, -2.75), Vector3(-3.3, 2.1, -4.1), 74.0],
	"stairs_climb": [Vector3(-3.5, 3.05, -5.1), Vector3(-3.05, 4.1, -2.4), 78.0],
	"stairs_top": [Vector3(-2.1, 5.12, -1.75), Vector3(-3.25, 3.5, -4.1), 74.0],
	"stairs_down": [Vector3(-3.5, 5.12, -2.15), Vector3(-3.25, 2.4, -5.2), 74.0],
	"tread_close": [Vector3(-3.0, 2.0, -6.35), Vector3(-3.35, 1.1, -5.2), 52.0],
	"floor_living": [Vector3(0.35, 2.22, -0.9), Vector3(-0.9, 0.6, -2.9), 66.0],
	"floor_close": [Vector3(-1.35, 1.55, -2.5), Vector3(-2.05, 0.6, -3.3), 55.0],
	"attic_floor": [Vector3(-1.55, 5.12, -2.75), Vector3(-2.35, 3.5, -4.3), 70.0],
	"back_west": [Vector3(-7.9, 1.6, -5.6), Vector3(-3.5, 0.9, -9.4), 74.0],
	"back_middle": [Vector3(0.6, 1.6, -9.4), Vector3(8.5, 1.0, -11.6), 74.0],
	"back_east": [Vector3(9.6, 1.6, -11.6), Vector3(15.2, 0.8, -8.6), 74.0],
	"back_return": [Vector3(12.8, 1.6, -11.1), Vector3(4.0, 1.4, -10.6), 74.0],
	"back_wide": [Vector3(3.0, 5.5, -19.5), Vector3(4.0, 0.8, -9.0), 74.0],
	"books_west": [Vector3(-0.45, 4.95, -1.85), Vector3(-1.8, 4.15, -1.85), 66.0],
	"books_east": [Vector3(0.45, 4.95, -1.9), Vector3(1.8, 4.15, -1.9), 66.0],
	"books_close": [Vector3(-1.0, 4.45, -1.6), Vector3(-1.6, 4.3, -1.6), 46.0],
	"books_back": [Vector3(-3.35, 5.12, -2.2), Vector3(-1.8, 4.1, -1.75), 70.0],
	"books_library": [Vector3(6.5, 1.55, -7.6), Vector3(6.5, 1.35, -8.8), 60.0],
	"books_living": [Vector3(2.3, 2.1, -1.4), Vector3(3.9, 2.2, -1.5), 62.0],
	"books_game": [Vector3(6.1, 4.5, -7.6), Vector3(6.0, 4.4, -8.8), 60.0],
	"book_stack": [Vector3(0.75, 1.75, -4.45), Vector3(1.14, 1.08, -4.52), 40.0],
	"terrace_entry": [Vector3(10.0, 7.62, -7.9), Vector3(7.6, 6.7, -4.4), 78.0],
	"terrace_west": [Vector3(5.75, 7.62, -6.75), Vector3(8.6, 6.6, -4.4), 78.0],
	"terrace_table": [Vector3(6.6, 7.5, -3.3), Vector3(8.4, 6.7, -4.9), 62.0],
	"terrace_above": [Vector3(4.6, 10.6, -9.6), Vector3(8.0, 6.0, -4.8), 66.0],
	"slide_start": [Vector3(9.3, 4.62, -4.0), Vector3(11.4, 3.3, -4.75), 66.0],
	"slide_mouth": [Vector3(10.35, 4.62, -4.6), Vector3(11.75, 3.1, -4.65), 70.0],
	"slide_start_side": [Vector3(12.9, 4.5, -2.6), Vector3(11.3, 3.2, -4.7), 60.0],
	"slide_start_below": [Vector3(13.4, 1.62, -2.0), Vector3(11.3, 3.0, -4.7), 60.0],
	"slide_from_pool": [Vector3(12.8, 0.1, 3.0), Vector3(11.5, 3.0, -4.4), 60.0],
	"slide_tub": [Vector3(10.5, 4.45, -4.9), Vector3(11.7, 3.0, -4.55), 55.0],
	"slide_jet": [Vector3(11.35, 3.75, -4.25), Vector3(11.75, 3.05, -4.95), 60.0],
	"slide_drain": [Vector3(10.0, 4.62, -5.6), Vector3(10.9, 3.0, -4.3), 60.0],
	"slide_pipe": [Vector3(13.2, 1.62, -6.6), Vector3(11.3, 2.2, -5.0), 68.0],
	"slide_under": [Vector3(12.6, 1.62, -3.2), Vector3(11.5, 3.0, -4.9), 60.0],
	"bar_shelves": [Vector3(5.3, 4.6, -4.98), Vector3(4.4, 4.35, -4.98), 75.0],
	"bar_taps": [Vector3(6.4, 4.55, -5.78), Vector3(5.5, 4.15, -5.18), 52.0],
	"bar_serving": [Vector3(5.02, 4.62, -3.9), Vector3(5.45, 4.0, -5.1), 70.0],
	"bar_sink": [Vector3(5.15, 4.5, -5.35), Vector3(4.42, 3.95, -5.75), 50.0],
	"bar_bottles": [Vector3(4.95, 4.55, -4.98), Vector3(4.4, 4.42, -4.98), 48.0],
	"bar_wide": [Vector3(8.3, 4.62, -6.1), Vector3(4.6, 4.1, -4.9), 70.0],
	"bar_front": [Vector3(6.75, 4.62, -5.0), Vector3(4.6, 4.05, -5.0), 74.0],
	"bar_close": [Vector3(5.95, 4.55, -4.55), Vector3(4.7, 4.1, -5.15), 60.0],
	"bar_behind": [Vector3(4.62, 4.62, -6.4), Vector3(5.0, 3.95, -4.4), 74.0],
	"bar_low": [Vector3(6.8, 3.9, -3.5), Vector3(5.1, 3.4, -5.1), 60.0],
	"back_shelf": [Vector3(5.45, 4.6, -5.0), Vector3(4.3, 4.5, -5.0), 70.0],
}

func _ready() -> void:
	Settings.persist = false
	InputRouter.simulated = true
	var out: String = "user://shots"
	var only: PackedStringArray = PackedStringArray()
	var preset: int = Settings.Preset.HIGH
	# A room's soft light and the Mobile renderer's shaders arrive over the first few dozen frames
	var settle: int = 90 if RenderingServer.get_current_rendering_method() == "mobile" else 24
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
		elif a.begins_with("hide="):
			# Leaves parts of the world out, to look at one of them quickly
			for part: String in a.trim_prefix("hide=").split(","):
				(get_parent().get_node(part) as Node3D).hide()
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
	var views: Dictionary = VIEWS.duplicate()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("cam="):
			var part: PackedStringArray = a.trim_prefix("cam=").split(":")
			var from: PackedFloat64Array = part[1].split_floats(",")
			var to: PackedFloat64Array = part[2].split_floats(",")
			views[part[0]] = [Vector3(from[0], from[1], from[2]), Vector3(to[0], to[1], to[2]), float(part[3])]
			only.append(part[0])
	for view: String in views:
		if not only.is_empty() and not only.has(view):
			continue
		var v: Array = views[view]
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
