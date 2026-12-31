class_name WalkFilm
extends CanvasLayer
## Does a walk saved by WalkRecorder again, on High Quality.
##   tools/film_walk.sh                                    film the last one, with sound
##   godot --path . -- --film --no-intro                   watch the last one live
## After --film: walk=FILE for another one, preset=0 to 3, scale=1.0, and smooth=0.12, the seconds over which the turning
## of the view is evened out (0 leaves it as you moved the mouse).

signal finished

## The light, the exposure and the smoothing settle for this long, behind black, before the walk begins.
const LEAD_IN: float = 2.0
const FADE: float = 0.6
## Further off than this from where she was, and something went differently from when you walked it.
const ASTRAY: float = 0.25

## The furthest she was from the recorded walk, and the step at which that was.
var worst: float = 0.0
var worst_at: int = 0

var _rows: PackedFloat32Array
var _uses: Array = []
var _start: Dictionary = {}
var _yaws: PackedFloat32Array = PackedFloat32Array()
var _pitches: PackedFloat32Array = PackedFloat32Array()
var _player: Player
var _step: int = -1
var _count: int = 0
var _cover: ColorRect

func _init(walk: Dictionary = {}, smooth: float = 0.12) -> void:
	# Before InputRouter, so that a jump is seen in the same step, and before she looks round.
	process_physics_priority = -200
	process_priority = -200
	layer = 100
	if not walk.is_empty():
		_read(walk, smooth)

func _ready() -> void:
	InputRouter.simulated = true
	_player = get_tree().get_first_node_in_group(&"player") as Player
	# The walk brings its own view.
	_player.camera.director.replaying = true
	set_physics_process(false)
	set_process(false)
	_cover = ColorRect.new()
	_cover.color = Color.BLACK
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cover)
	if _count == 0:
		_from_command_line()

func _from_command_line() -> void:
	Settings.persist = false
	Settings.invert_y = false
	Settings.fps_cap = 0
	var opt: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		if a.contains("="):
			opt[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	var file: String = opt.get("walk", last())
	if not file.is_empty() and not file.contains("/"):
		file = WalkRecorder.FOLDER.path_join(file)
	var walk: Variant = null
	if file != "" and FileAccess.file_exists(file):
		walk = FileAccess.open(file, FileAccess.READ).get_var()
	if not walk is Dictionary or not (walk as Dictionary).has("rows") or (walk["rows"] as PackedFloat32Array).is_empty():
		printerr("No recorded walk%s. Play the game, press R, walk about, and press R again." % (" in " + file if file != "" else ""))
		get_tree().quit(1)
		return
	_read(walk, float(opt.get("smooth", "0.12")))
	Settings.set_preset(int(opt.get("preset", str(Settings.Preset.HIGH))) as Settings.Preset)
	Settings.graphics["render_scale"] = float(opt.get("scale", "1.0"))
	Settings.commit()
	for other: Node in get_parent().find_children("*", "CanvasLayer", false, false):
		if other != self:
			(other as CanvasLayer).hide()
	print("Filming %s, %.0f seconds" % [file.get_file(), length()])
	await begin(LEAD_IN)
	print("WALK BEGINS AT PICTURE %d" % Engine.get_process_frames())
	await finished
	if worst > ASTRAY:
		print("She strayed %.2f m from the walk you recorded, %.1f seconds in" % [worst, worst_at / float(Engine.physics_ticks_per_second)])
	get_tree().quit()

## The newest saved walk, or "".
static func last() -> String:
	var names: PackedStringArray = PackedStringArray()
	if DirAccess.dir_exists_absolute(WalkRecorder.FOLDER):
		for n: String in DirAccess.get_files_at(WalkRecorder.FOLDER):
			if n.ends_with(".walk"):
				names.append(n)
	names.sort()
	return "" if names.is_empty() else WalkRecorder.FOLDER.path_join(names[-1])

func length() -> float:
	return _count / float(Engine.physics_ticks_per_second)

## Puts the house and her as they were, waits for the light to settle, and sets off.
func begin(lead_in: float) -> void:
	var first: Vector3 = _place(0)
	for path: String in _start["doors"]:
		var door: Door = get_parent().get_node_or_null(path) as Door
		if door != null:
			door.put(_start["doors"][path])
	for path: String in _start["lamps"]:
		var lamp: Lamp = get_parent().get_node_or_null(path) as Lamp
		if lamp != null:
			lamp.put(_start["lamps"][path])
	Settings.field_of_view = _start["fov"]
	Settings.head_bob = _start["head_bob"]
	Settings.camera_distance = _rows[WalkRecorder.At.DISTANCE]
	_player.teleport(first, _yaws[0], _pitches[0])
	if _player.person != null:
		_player.person.facing = _start["facing"]
	for i: int in ceili(lead_in * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
	_step = 0
	set_physics_process(true)
	set_process(true)

func _read(walk: Dictionary, smooth: float) -> void:
	_rows = walk["rows"]
	_uses = (walk["uses"] as Array).duplicate()
	_start = walk["start"]
	@warning_ignore("integer_division")
	_count = _rows.size() / WalkRecorder.At.ROW
	var turned: float = 0.0
	for i: int in _count:
		var yaw: float = _of(i, WalkRecorder.At.YAW)
		turned = yaw if i == 0 else turned + wrapf(yaw - turned, -PI, PI)
		_yaws.append(turned)
		_pitches.append(_of(i, WalkRecorder.At.PITCH))
	var wide: float = smooth * float(walk["rate"])
	if wide > 0.1:
		_yaws = _even(_yaws, wide)
		_pitches = _even(_pitches, wide)

## A weighted mean of the moments before and after, so the view neither lags nor jerks.
static func _even(of: PackedFloat32Array, wide: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var reach: int = ceili(wide * 3.0)
	for i: int in of.size():
		var sum: float = 0.0
		var weight: float = 0.0
		for k: int in range(-reach, reach + 1):
			var w: float = exp(-0.5 * k * k / (wide * wide))
			sum += of[clampi(i + k, 0, of.size() - 1)] * w
			weight += w
		out.append(sum / weight)
	return out

func _of(step: int, what: int) -> float:
	return _rows[step * WalkRecorder.At.ROW + what]

func _place(step: int) -> Vector3:
	return Vector3(_of(step, 0), _of(step, 1), _of(step, 2))

func _physics_process(delta: float) -> void:
	if _step >= _count:
		InputRouter.clear_simulation()
		set_physics_process(false)
		set_process(false)
		finished.emit()
		return
	var buttons: int = int(_of(_step, WalkRecorder.At.BUTTONS))
	# The view is evened out but she goes where she went, so the stick turns by the difference.
	var stick: Vector2 = Vector2(_of(_step, WalkRecorder.At.STICK), _of(_step, WalkRecorder.At.STICK + 1))
	InputRouter.sim_move = stick.rotated(wrapf(_of(_step, WalkRecorder.At.YAW) - _player.rotation.y, -PI, PI))
	InputRouter.sim_run = buttons & WalkRecorder.Held.RUN
	InputRouter.sim_jump = buttons & WalkRecorder.Held.JUMP
	InputRouter.sim_descend = buttons & WalkRecorder.Held.DESCEND
	InputRouter.sim_close = buttons & WalkRecorder.Held.CLOSE
	InputRouter.quiet = maxf(_of(_step, WalkRecorder.At.QUIET) - delta, 0.0)
	Settings.camera_distance = _of(_step, WalkRecorder.At.DISTANCE)
	while not _uses.is_empty() and int(_uses[0][0]) <= _step and _player.free_to_use():
		var use: Array = _uses.pop_front()
		_player.aim_at(get_parent().get_node_or_null(use[1]) if use[1] != "" else null)
		InputRouter.press_interact()
	# After that, because sitting down puts her elsewhere at once.
	_keep_to_it()
	_step += 1

## Tiny differences would add up over a long walk, so each step begins exactly where it did. Seats and the slide place her themselves.
func _keep_to_it() -> void:
	var at: Vector3 = _place(_step)
	var off: float = _player.global_position.distance_to(at)
	if off > worst:
		worst = off
		worst_at = _step
	var state: StringName = _player.state_name()
	if state == &"Seated" or state == &"SlideRiding" or state != WalkRecorder.STATES[int(_of(_step, WalkRecorder.At.STATE))]:
		return
	_player.global_position = at
	_player.velocity = Vector3(_of(_step, WalkRecorder.At.SPEED), _of(_step, WalkRecorder.At.SPEED + 1), _of(_step, WalkRecorder.At.SPEED + 2))

func _process(_delta: float) -> void:
	var now: float = clampf(_step - 1 + Engine.get_physics_interpolation_fraction(), 0.0, _count - 1.0)
	var i: int = mini(int(now), _count - 2) if _count > 1 else 0
	var k: float = now - i
	var j: int = mini(i + 1, _count - 1)
	InputRouter.add_look(Vector2(wrapf(_player.rotation.y - lerpf(_yaws[i], _yaws[j], k), -PI, PI), _player.pitch - lerpf(_pitches[i], _pitches[j], k)))
	var rate: float = Engine.physics_ticks_per_second
	_cover.color.a = maxf(1.0 - now / rate / FADE, 1.0 - (_count - 1 - now) / rate / FADE)
	_cover.visible = _cover.color.a > 0.0
