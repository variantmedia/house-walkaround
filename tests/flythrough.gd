extends Node
## Flies a drone camera along tests/flythrough.json (made by tools/pipeline/flight.py).
##   godot --path . -- --fly --no-intro                         watch it live
##   godot --path . --fixed-fps 60 --write-movie fly.avi -- --fly --no-intro      film it, with sound
##   godot --path . -- --fly --check                            list anything the drone would touch
## Filming in pieces: --fixed-fps 24 -- --fly out=DIR from=FRAME to=FRAME saves pictures instead.

const LEAD_IN: int = 24

var _poses: Array = []
var _notes: Dictionary = {}
var _rate: float = 60.0
var _camera: Camera3D
var _door_opened: bool = false

func _ready() -> void:
	process_priority = -10
	Settings.persist = false
	InputRouter.simulated = true
	var opt: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		if a.contains("="):
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/flythrough.json"))
	_poses = data["poses"]
	_notes = data["notes"]
	_rate = data["rate"]
	Settings.set_preset(int(opt.get("preset", str(Settings.Preset.HIGH))) as Settings.Preset)
	Settings.graphics["render_scale"] = float(opt.get("scale", "1.0"))
	if opt.has("fire"):
		Settings.graphics["fire"] = int(opt["fire"])
	Settings.commit()
	for layer: Node in get_parent().find_children("*", "CanvasLayer", false):
		(layer as CanvasLayer).hide()
	_camera = Camera3D.new()
	_camera.near = 0.04
	_camera.far = 4000.0
	add_child(_camera)
	_place(0.0)
	_camera.make_current()
	if OS.get_cmdline_user_args().has("--check"):
		await _check()
	elif opt.has("out"):
		await _film(opt)
	else:
		var began: float = 0.0
		# Only the soundtrack is wanted: skip the pictures
		get_viewport().disable_3d = OS.get_cmdline_user_args().has("--sound-only")
		for i: int in LEAD_IN:
			await get_tree().process_frame
		while began < length():
			_place(began)
			await get_tree().process_frame
			began += get_process_delta_time()
	get_tree().quit()

func length() -> float:
	return (_poses.size() - 1) / _rate

func _place(time: float) -> void:
	var at: float = clampf(time * _rate, 0.0, _poses.size() - 1.001)
	var a: Array = _poses[int(at)]
	var b: Array = _poses[int(at) + 1]
	var k: float = at - floorf(at)
	var v: Array[float] = []
	for i: int in 7:
		v.append(lerpf(a[i], b[i], k))
	_camera.fov = v[6]
	_camera.global_transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(v[4]), deg_to_rad(v[3]), deg_to_rad(v[5]))), Vector3(v[0], v[1], v[2]))
	if not _door_opened and time > float(_notes["door"]) - 2.6:
		_door_opened = true
		var door: Door = get_parent().get_node(^"Cottage/FrontDoor") as Door
		if not door.is_open:
			door.interact(null)

## Saves frames from..to-1. The world is run up to that moment first, so pieces filmed apart match.
func _film(opt: Dictionary) -> void:
	var fps: float = float(opt.get("fps", "24"))
	var from: int = int(opt.get("from", "0"))
	var to: int = mini(int(opt.get("to", "999999")), int(length() * fps))
	var every: int = int(opt.get("every", "1"))
	var warm: int = int(opt.get("warm", "40"))
	DirAccess.make_dir_recursive_absolute(opt["out"])
	get_viewport().disable_3d = true
	for i: int in range(-LEAD_IN, from - warm):
		_place(i / fps)
		await get_tree().process_frame
	get_viewport().disable_3d = false
	for i: int in range(from - warm, to):
		if every > 1 and i >= from and (i - from) % every > 0:
			continue
		_place(i / fps)
		await RenderingServer.frame_post_draw
		if i >= from:
			get_viewport().get_texture().get_image().save_jpg("%s/f%05d.jpg" % [opt["out"], i], 0.96)

func _check() -> void:
	_door_opened = false
	_place(1000.0)
	# Beams, lamps and plants have no colliders of their own, so give every visible thing one.
	# Trees can't be read back here: look at the pictures for those.
	for node: Node in get_parent().find_children("*", "MeshInstance3D", true, false):
		if String(node.name).begins_with("Motes"):
			continue        # dust in the air
		if (node as MeshInstance3D).mesh != null and not (node as MeshInstance3D).mesh is BoxMesh:
			var body: StaticBody3D = StaticBody3D.new()
			body.collision_layer = 1 << 19
			var solid: CollisionShape3D = CollisionShape3D.new()
			solid.shape = (node as MeshInstance3D).mesh.create_trimesh_shape()
			body.add_child(solid)
			node.add_child(body)
	for i: int in 80:
		await get_tree().physics_frame
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = 0.16
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = 1 | 1 << 19
	var space: PhysicsDirectSpaceState3D = _camera.get_world_3d().direct_space_state
	var last: String = ""
	var from: float = 0.0
	for i: int in _poses.size():
		query.transform = Transform3D(Basis.IDENTITY, Vector3(_poses[i][0], _poses[i][1], _poses[i][2]))
		var now: String = ""
		for hit: Dictionary in space.intersect_shape(query, 4):
			now += str((hit["collider"] as Node).get_path()).trim_prefix("/root/Main/") + " "
		if now != last:
			if last != "":
				print("touches %s from %.2f s to %.2f s near %s" % [last, from, i / _rate, query.transform.origin.snapped(Vector3.ONE * 0.01)])
			last = now
			from = i / _rate
	print("checked %d places" % _poses.size())
