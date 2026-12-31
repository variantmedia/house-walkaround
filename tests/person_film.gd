extends Node3D
## Directs her through a list of things to do and lays pictures of it side by side.
##   godot --fixed-fps 60 --path . res://tests/person_film.tscn -- out=/tmp/walk.png world=course cell=300x420 do="cam:2,1.2,0;move:0,1;wait:1;film:8:0.1"
## Steps, separated by semicolons:
##   at:x,y,z:YAW  yaw:DEG  pitch:DEG  move:x,y  run:0|1  jump:0|1  down:0|1  close:0|1  use  wait:SECONDS
##   cam:x,y,z:FOV:HEIGHT:AHEAD  a camera beside her, in her own frame, looking at that height and that far in front; cam:game is the game's own view;
##   cam:best:DISTANCE:HEIGHT finds a clear side to watch from
##   from:x,y,z:FOV  a camera that stays put and watches her; from:x,y,z:FOV:x,y,z  one that watches a place     film:COUNT:GAP     sit:N or sit:x,y,z  the nearest seat
##   lean:WAY:HEIGHT:DEPTH on the course, a block to lean on (forearms, hands, back, one, shoulder); lean alone, whatever is near
##   warm:FRAMES  draws that many without keeping them: the Mobile renderer shows some things unlit until its shaders are ready
##   portrait:SECONDS  the view comes round to her face by a fire (use with cam:game)     lamps:0|1  puts the lamps out, or lights them
##   soft:0|1  the soft background off or on, whatever the preset says (it shows in cam:game)
##   thing:MODEL:x,h,z once sat on the course, a table with a thing on it: x to her left, h over the seat, z ahead of her hips
##   pick  put  sip  turn  what she does with the thing beside her     slide  soak:0..1  arms:0|1|2 (hang, hands together, holding a wrist)  weight:-1..1  habit:NAME  settle:HANDS:FEET (once sat)  look:x,y,z
## world: course for the grey-box course, house for the real place. hide=Vegetation,Garden leaves parts out.
##   smooth=1 smooths edges; as_is=1 keeps the preset's own sharpness; seed=7 gives her the same whims every time.
##   bare=1 lets her go through things as she did before she could feel them (person_touch.gd), to compare.
##   skip=self,fingers leaves out some of what she feels (PersonTouch.skip).
##   reach=1 has her put a hand on all she could, and not only when she feels like it (person_reach.gd).
##   still=1 leaves fire and water unsolved, which without a graphics card saves minutes.
##   lit=1 puts a plain lamp beside the camera, to see how things lie and not how they are lit.
##   touches=1 draws everything she can take hold of or lean on (contacts.res).

var _player: Player
var _camera: Camera3D
var _beside: Vector3 = Vector3(1.8, 1.1, 2.2)
var _height: float = 0.95
var _ahead: float = 0.0
var _fixed: bool = false
var _aim: Vector3 = Vector3.INF
var _game: bool = false
var _pictures: Array[Image] = []
var _cell: Vector2i = Vector2i(300, 420)
var _across: int = 0
var _root: Node

func _ready() -> void:
	Settings.persist = false
	InputRouter.simulated = true
	var args: Dictionary = {"out": "user://film.png", "world": "course", "do": "film:1:0", "preset": "1", "hide": ""}
	for a: String in OS.get_cmdline_user_args():
		if a.contains("="):
			args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	if args.has("cell"):
		_cell = Vector2i(int(String(args["cell"]).get_slice("x", 0)), int(String(args["cell"]).get_slice("x", 1)))
	_across = int(args.get("across", 0))
	Settings.set_preset(int(args["preset"]) as Settings.Preset)
	# as_is=1 keeps the sharpness of the preset itself.
	if not args.has("as_is"):
		Settings.graphics["render_scale"] = 1.0
	Settings.graphics["max_fps"] = 0
	# The software renderer has no 2x smoothing of edges, and quietly does none; 4x it can do.
	Settings.graphics["msaa"] = 2 if args.has("smooth") else Settings.graphics["msaa"]
	Settings.commit()
	get_window().size = _cell
	RenderingServer.render_loop_enabled = false
	_root = (load("res://tests/test_course.tscn" if args["world"] == "course" else "res://scenes/main.tscn") as PackedScene).instantiate()
	if args.has("still"):
		for sim: Node in _root.find_children("*", "Node", true, false):
			if sim is FireSim or sim is WaterSim:
				sim.set(&"prewarm_steps", 0)
				sim.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_root)
	for part: String in String(args["hide"]).split(",", false):
		(_root.get_node(part) as Node3D).hide()
	if args["world"] == "course":
		_light()
	elif args.has("touches"):
		var view: ContactView = ContactView.new()
		view.world = _root
		add_child(view)
	for layer: Node in _root.find_children("*", "CanvasLayer", false):
		(layer as CanvasLayer).hide()
	_player = get_tree().get_first_node_in_group(&"player") as Player
	_player.person.hands.always = args.has("reach")
	if args.has("skip"):
		PersonTouch.skip = String(args["skip"]).split(",")
	if args.has("bare"):
		PersonTouch.on = false
		_player.person.gait.soles = null
	# seed=N: she has the same whims every time, so that two films can be compared.
	if args.has("seed"):
		for whims: RandomNumberGenerator in [_player.person.get(&"_rng"), _player.person.face.get(&"_rng"), _player.person.things.get(&"_rng")]:
			whims.seed = int(args["seed"])
	_camera = Camera3D.new()
	_camera.fov = 40.0
	_camera.near = 0.04
	_camera.process_priority = 100
	add_child(_camera)
	_camera.make_current()
	if args.has("lit"):
		var lamp: OmniLight3D = OmniLight3D.new()
		lamp.position = Vector3(-0.5, 0.5, 0.0)
		lamp.omni_range = 6.0
		lamp.light_energy = 1.6
		_camera.add_child(lamp)
	_run.call_deferred(args)

func _light() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.50, 0.56)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.80, 0.9)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var w: WorldEnvironment = WorldEnvironment.new()
	w.environment = env
	add_child(w)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0.0)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	add_child(sun)

func _numbers(text: String) -> Vector3:
	var p: PackedStringArray = text.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]) if p.size() > 2 else 0.0)

func _run(args: Dictionary) -> void:
	await _pass(0.3)
	for step: String in String(args["do"]).split(";", false):
		var part: PackedStringArray = step.strip_edges().split(":")
		match part[0]:
			"at":
				_player.teleport(_numbers(part[1]), deg_to_rad(float(part[2])))
			"yaw":
				_player.rotation.y = deg_to_rad(float(part[1]))
			"pitch":
				_player.pitch = deg_to_rad(float(part[1]))
			"move":
				var m: Vector3 = _numbers(part[1])
				InputRouter.sim_move = Vector2(m.x, m.y)
			"run":
				InputRouter.sim_run = part[1] == "1"
			"jump":
				InputRouter.sim_jump = part[1] == "1"
			"down":
				InputRouter.sim_descend = part[1] == "1"
			"close":
				InputRouter.sim_close = part[1] == "1"
			"use":
				InputRouter.press_interact()
			"wait":
				await _pass(float(part[1]))
			"cam":
				_game = part[1] == "game"
				_fixed = false
				if part[1] == "best":
					_beside = _best(float(part[2]) if part.size() > 2 else 1.9)
					_camera.fov = 44.0
					_height = float(part[3]) if part.size() > 3 else 0.6
				elif not _game:
					_beside = _numbers(part[1])
					_camera.fov = float(part[2]) if part.size() > 2 else 40.0
					_height = float(part[3]) if part.size() > 3 else 0.95
					_ahead = float(part[4]) if part.size() > 4 else 0.0
			"from":
				_fixed = true
				_game = false
				_camera.global_position = _numbers(part[1])
				_aim = _numbers(part[3]) if part.size() > 3 else Vector3.INF
				_camera.fov = float(part[2]) if part.size() > 2 else 40.0
			"film":
				for i: int in int(part[1]):
					await _picture()
					await _pass(float(part[2]))
			"sit":
				var seat: Seat = _seat(part[1])
				if _player.state_name() == &"Seated":
					_player.change_state(&"Walking")
				var way: Vector3 = Basis(Vector3.UP, seat.facing_yaw()) * Vector3.FORWARD
				_player.teleport(seat.eye_position() + way * float(part[2] if part.size() > 2 else "0.75") + Vector3.DOWN * 0.95, seat.facing_yaw())
				await _pass(0.2)
				_player.sit(seat)
			"thing":
				_table(part[1], _numbers(part[2]))
			"pick":
				_player.person.pick_up()
			"put":
				_player.person.things.put_down()
			"sip":
				_player.person.things.set(&"_next_sip", 0.0)
			"turn":
				_player.person.things.turn()
			"slide":
				_player.ride_slide(_root.find_children("*", "Waterslide", true, false)[0] as Waterslide if args["world"] != "course" else (_root as TestCourse).slide)
			"soak":
				_player.person.soak = float(part[1])
				_player.person.soak_line = 1.5
			"arms", "weight":
				# Holds her to one way of standing.
				_player.person.set(&"_next_shift", 9999.0)
				_player.person.set(&"_next_habit", 9999.0)
				if part[0] == "arms":
					_player.person.set(&"_arms_next", int(part[1]))
				else:
					_player.person.set(&"_weight_goal", float(part[1]))
					_player.person.call(&"_settle_feet", signf(float(part[1])))
			"settle":
				_player.person.set(&"_next_seat_habit", 9999.0)
				_player.person.make_comfortable(int(part[1]), int(part[2]))
			"lean":
				var her: Person = _player.person
				her.set(&"_idle", 1.0)
				her.lean_on(_block(part[1], float(part[2]), float(part[3])) if part.size() > 3 else her.call(&"_somewhere_to_lean"))
			"habit":
				_player.person.set(&"_idle", 20.0)
				_player.person.set(&"_habit", StringName(part[1]))
				_player.person.set(&"_habit_at", 0.0)
			"warm":
				RenderingServer.render_loop_enabled = true
				for i: int in int(part[1]):
					await RenderingServer.frame_post_draw
				RenderingServer.render_loop_enabled = false
			"portrait":
				# As if nothing had been touched for a while; then the time it takes to come round.
				InputRouter.quiet = Portrait.WAIT
				await _pass(float(part[1]) if part.size() > 1 else 9.0)
				print("  portrait %.2f, light %.2f, exposure %.2f" % [_player.camera.portrait.mix, _player.camera.portrait.reading, (_player.camera.attributes as CameraAttributesPractical).exposure_multiplier])
			"soft":
				Settings.set_graphic("focus", part[1] == "1")
			"lamps":
				# Puts out, or lights, every lamp but the fires.
				for l: Node in _root.find_children("*", "OmniLight3D", true, false):
					if not l.get_parent() is Fireplace and not _player.is_ancestor_of(l):
						(l as Node3D).visible = part[1] == "1"
			"say":
				if _player.person.mode == Person.Mode.SEAT:
					var s: Seat = _player.person.get(&"_seat")
					var h: Vector3 = _player.person.global_transform * _player.person.body.at(&"pelvis") - s.eye_position()
					var fwd: Vector3 = Basis(Vector3.UP, s.facing_yaw()) * Vector3.FORWARD
					print("  hips %.2f ahead, %.2f up; at %s spot %s sat %s" % [h.dot(fwd), h.y, _player.person.get(&"_at"), (_player.person.get(&"_plan") as Dictionary)["spot"], _player.person.is_sat()])
				print("  view %.2f m from her at %s, ghost %.2f" % [_player.person.distance_to_view(_player.camera.global_position), _player.camera.global_position.snappedf(0.01), _player.person.ghost])
				print(_player.state_name(), " at ", _player.global_position.snappedf(0.01), " prompt '", _player._prompt, "'")
	_sheet(args["out"])
	get_tree().quit()

## A place to watch her from that nothing stands in front of.
func _best(away: float) -> Vector3:
	var top: float = -1.0
	var best: Vector3 = Vector3(1, 1, 1)
	var turn: Basis = Basis(Vector3.UP, _player.person.facing + PI)
	var from: Vector3 = _player.person.eyes() + Vector3.DOWN * 0.15
	for deg: float in [60.0, -60.0, 85.0, -85.0, 35.0, -35.0, 115.0, -115.0, 150.0]:
		var out: Vector3 = Basis(Vector3.UP, deg_to_rad(deg)) * Vector3(0.0, 0.25, 1.0).normalized() * away
		var room: float = _player.camera._clear(from, turn * out)
		if room > top + 0.08:
			top = room
			best = (from - _player.person.position_now()) * Vector3.UP + out * room
	return best

## Something plain to lean on, put where she already stands right for it.
func _block(which: String, high: float, deep: float) -> PersonLean.Plan:
	var her: Person = _player.person
	var at: Vector3 = her.position_now()
	var way: PersonLean.Way = PersonLean.Way.keys().find(which.to_upper()) as PersonLean.Way
	var into: Vector3 = Basis(Vector3.UP, her.facing) * (Vector3.BACK if way == PersonLean.Way.BACK else Vector3.LEFT if way == PersonLean.Way.SHOULDER else Vector3.FORWARD)
	var plan: PersonLean.Plan = null
	if way == PersonLean.Way.SHOULDER:
		high = 2.1
		plan = her.leans.on_jamb({"at": at, "out": -into, "face": 0.0}, her.facing, at.y)
	else:
		var shape: PackedFloat32Array = PackedFloat32Array()
		for i: int in Contacts.SHAPE:
			var past: float = (i - Contacts.SHAPE_AT) * Contacts.SHAPE_STEP
			shape.append(0.0 if past >= 0.0 and past <= deep else -0.12)
		for p: PersonLean.Plan in her.leans.on_edge({"at": at + Vector3.UP * high, "out": -into, "deep": deep, "kind": &"top", "left": 0.5, "right": 0.5, "room": 0.6, "prop": 0.0, "beside": 0.0, "elbow_left": -0.12, "elbow_right": -0.12, "shape": shape}, her.facing, at.y):
			if p.way == way:
				plan = p
	var by: Vector3 = at - plan.spot
	plan.at += by
	plan.spot = at
	var box: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(1.6 if way != PersonLean.Way.SHOULDER else 0.12, high if deep > 0.15 or high > 2.0 else 0.06, deep)
	box.mesh = mesh
	add_child(box)
	box.global_transform = Transform3D(Basis.looking_at(into), at + by + into * deep * 0.5 + Vector3.UP * (high - mesh.size.y * 0.5))
	return plan

## A table on the course beside where she sits, and something on it.
func _table(model: String, at: Vector3) -> void:
	var her: Person = _player.person
	var things: Things = Things.current
	if things == null:
		things = Things.new()
		things.bare = true
		add_child(things)
	var hips: Vector3 = her.body.at(&"pelvis")
	var top: Vector3 = her.frame() * (hips + at)
	var k: int = 0 if at.x > 0.1 else 1
	var way: Vector3 = (her.frame().basis * (at * Vector3(1.0, 0.0, 1.0) - Vector3(0.165 if k == 0 else -0.165, 0.0, 0.0))).normalized()
	var spot: Dictionary = {"seat": SeatShapes.key((her.get(&"_seat") as Seat).eye_position()), "model": model, "hand": k}
	if model.begins_with("book"):
		var turn: Basis = Basis(Vector3.UP, atan2(way.x, way.z) - (PI * 0.5 - PersonThings.SKEW))
		spot["under"] = Transform3D(turn, top + way * 0.035)
		spot["at"] = Transform3D(turn, top - way * 0.02 + Vector3.UP * 0.0518 - turn * Vector3(-0.07, 0.0, 0.0))
	else:
		var palm: Vector3 = her.frame().basis * PersonGrip.way_to(&"cup", k, her.frame().basis.inverse() * -way, Vector3.UP)[1]
		spot["at"] = Transform3D(Basis(Vector3.UP, atan2(palm.x, palm.z)), top + Vector3.UP * 0.0055)
	things.add(spot)
	var box: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(0.5, 0.04, 0.4)
	box.mesh = mesh
	add_child(box)
	box.global_transform = Transform3D(her.frame().basis, top + way * 0.12 * Vector3(1.0, 0.0, 1.0) + Vector3.DOWN * 0.02)

func _seat(which: String) -> Seat:
	var all: Array[Node] = _root.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return n is Seat)
	if (_root as TestCourse) != null:
		return (_root as TestCourse).seat
	if not which.contains(","):
		return all[int(which)] as Seat
	var at: Vector3 = _numbers(which)
	all.sort_custom(func(a: Node, b: Node) -> bool: return (a as Node3D).global_position.distance_to(at) < (b as Node3D).global_position.distance_to(at))
	return all[0] as Seat

func _pass(seconds: float) -> void:
	for i: int in roundi(seconds * 60.0):
		await get_tree().process_frame

func _process(_delta: float) -> void:
	if _player == null or _camera == null:
		return
	if _game:
		_camera.global_transform = _player.camera.global_transform
		_camera.fov = _player.camera.fov
		_camera.attributes = _player.camera.attributes
		return
	_camera.attributes = null
	var at: Vector3 = _player.person.position_now()
	if _player.person.mode == Person.Mode.SEAT:
		at = _player.person.global_position
	if not _fixed:
		_camera.global_position = at + Basis(Vector3.UP, _player.person.facing + PI) * _beside
	if _fixed and _aim.is_finite():
		_camera.look_at(_aim)
		return
	_camera.look_at(at + Basis(Vector3.UP, _player.person.facing + PI) * Vector3(0.0, _height, _ahead))

func _picture() -> void:
	RenderingServer.render_loop_enabled = true
	# The first drawn frame after a pause still shows the lighting of the last one.
	var began: int = Time.get_ticks_msec()
	for i: int in 2 if _pictures.size() > 0 else 6:
		await RenderingServer.frame_post_draw
	_pictures.append(get_viewport().get_texture().get_image())
	RenderingServer.render_loop_enabled = false
	print("picture %d took %.1f s, at %.1f s" % [_pictures.size(), (Time.get_ticks_msec() - began) / 1000.0, Time.get_ticks_msec() / 1000.0])

func _sheet(path: String) -> void:
	if _pictures.is_empty():
		return
	var wide: int = _across if _across > 0 else mini(_pictures.size(), 8)
	var size: Vector2i = _pictures[0].get_size()
	var sheet: Image = Image.create(size.x * wide, size.y * ceili(float(_pictures.size()) / wide), false, _pictures[0].get_format())
	for i: int in _pictures.size():
		@warning_ignore("integer_division")
		sheet.blit_rect(_pictures[i], Rect2i(Vector2i.ZERO, size), Vector2i(size.x * (i % wide), size.y * (i / wide)))
	sheet.save_png(path)
	print("saved ", path, " ", sheet.get_size())
