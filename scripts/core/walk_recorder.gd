class_name WalkRecorder
extends CanvasLayer
## Press R and walk about, and R again to stop. What is kept is what you did, not what you saw, so walk on Performance:
## tools/film_walk.sh does the same walk again on High Quality, a picture at a time, and films it (see walk_film.gd).

const FOLDER: String = "user://walks"
const STATES: Array[StringName] = [&"Walking", &"Running", &"Falling", &"SurfaceSwimming", &"Underwater", &"SlideRiding", &"Seated"]
## What is kept of each physics step, in this order: where she is, how fast she goes, which way you look, the stick,
## the buttons, how far back the view is, how long since you touched anything, and what she is doing.
enum At { PLACE = 0, SPEED = 3, YAW = 6, PITCH = 7, STICK = 8, BUTTONS = 10, DISTANCE = 11, QUIET = 12, STATE = 13, ROW = 14 }
enum Held { RUN = 1, JUMP = 2, DESCEND = 4, CLOSE = 8 }

var recording: bool = false

var _rows: PackedFloat32Array = PackedFloat32Array()
var _uses: Array = []
var _start: Dictionary = {}
var _player: Player
var _label: Label
var _said: float = 0.0

func _ready() -> void:
	# After InputRouter has read the keys, before she moves.
	process_physics_priority = -50
	_player = get_tree().get_first_node_in_group(&"player") as Player
	_player.used.connect(_on_used)
	_label = Label.new()
	_label.position = Vector2(24.0, 20.0)
	_label.add_theme_font_size_override(&"font_size", 20)
	_label.add_theme_constant_override(&"outline_size", 6)
	_label.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.6))
	add_child(_label)
	hide()

func _exit_tree() -> void:
	if recording:
		stop()

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"record") or InputRouter.simulated:
		return
	if recording:
		var file: String = stop()
		_say("Walk saved, %s. To film it: tools/film_walk.sh" % _clock() if file != "" else "The walk could not be saved")
	elif not start():
		_say("Stand up first, then press %s to record" % Settings.key_label(&"record"))

## False if she is sitting, swimming or on the slide: a walk begins on her feet.
func start() -> bool:
	if not _player.is_grounded_state() or not _player.free_to_use():
		return false
	_rows.clear()
	_uses.clear()
	_start = {"doors": {}, "lamps": {}, "fov": Settings.field_of_view, "head_bob": Settings.head_bob, "facing": _player.person.facing if _player.person != null else 0.0}
	for n: Node in get_parent().find_children("*", "", true, false):
		if n is Door:
			_start["doors"][String(get_parent().get_path_to(n))] = (n as Door).is_open
		elif n is Lamp:
			_start["lamps"][String(get_parent().get_path_to(n))] = (n as Lamp).lit
	recording = true
	return true

## Saves the walk and returns the name of the file, or "" if that failed.
func stop() -> String:
	recording = false
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var file: String = "%s/%s.walk" % [FOLDER, Time.get_datetime_string_from_system().replace(":", "-")]
	var f: FileAccess = FileAccess.open(file, FileAccess.WRITE)
	if f == null:
		push_warning("Could not save the walk: " + error_string(FileAccess.get_open_error()))
		return ""
	f.store_var({"rate": Engine.physics_ticks_per_second, "start": _start, "rows": _rows, "uses": _uses})
	return file

func _physics_process(_delta: float) -> void:
	if not recording:
		return
	var p: Vector3 = _player.global_position
	var v: Vector3 = _player.velocity
	# Which way she goes, seen the way you look.
	var stick: Vector2 = InputRouter.move_vector().rotated(_player.steer)
	var buttons: int = (Held.RUN if InputRouter.run_held() else 0) | (Held.JUMP if InputRouter.jump_held() else 0) \
		| (Held.DESCEND if InputRouter.descend_held() else 0) | (Held.CLOSE if InputRouter.close_held() else 0)
	_rows.append_array(PackedFloat32Array([p.x, p.y, p.z, v.x, v.y, v.z, _player.rotation.y, _player.pitch, stick.x, stick.y,
		buttons, Settings.camera_distance, InputRouter.quiet, STATES.find(_player.state_name())]))

func _process(delta: float) -> void:
	_said = maxf(_said - delta, 0.0)
	visible = recording or _said > 0.0
	if recording:
		_label.text = "Recording %s, %s to stop" % [_clock(), Settings.key_label(&"record")]

func _on_used(target: Node) -> void:
	if recording:
		@warning_ignore("integer_division")
		_uses.append([_rows.size() / At.ROW, String(get_parent().get_path_to(target)) if target != null else ""])

func _say(text: String) -> void:
	_label.text = text
	_said = 6.0

func _clock() -> String:
	@warning_ignore("integer_division")
	var seconds: int = _rows.size() / At.ROW / Engine.physics_ticks_per_second
	@warning_ignore("integer_division")
	return "%d:%02d" % [seconds / 60, seconds % 60]
