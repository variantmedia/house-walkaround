extends Node
## Single source of player intent. Gameplay reads only this node, never Input
## directly, so keyboard, mouse, gamepad, touch and tests all share one path.

signal interact_pressed

var touch_move: Vector2 = Vector2.ZERO
var touch_jump: bool = false
var touch_descend: bool = false
var touch_run: bool = false
## When true (tests and the benchmark) devices are ignored and sim_* is used.
var simulated: bool = false
var sim_move: Vector2 = Vector2.ZERO
var sim_run: bool = false
var sim_jump: bool = false
var sim_descend: bool = false
var sim_close: bool = false
## False while a menu is open.
var enabled: bool = true
## Seconds since the player last did anything at all.
var quiet: float = 0.0

var _look: Vector2 = Vector2.ZERO
var _jump_was_held: bool = false
var _jump_edge: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100
	interact_pressed.connect(stir)

func _unhandled_input(event: InputEvent) -> void:
	if not enabled or simulated:
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		add_look(motion.screen_relative * 0.0022 * Settings.mouse_sensitivity)
	elif event.is_action_pressed(&"interact"):
		interact_pressed.emit()
	elif event.is_action_pressed(&"zoom_in"):
		zoom(-0.15)
	elif event.is_action_pressed(&"zoom_out"):
		zoom(0.15)

## Something was touched.
func stir() -> void:
	quiet = 0.0

## Moves the view nearer to her or further off. All the way in sees through her eyes.
func zoom(by: float) -> void:
	stir()
	var next: float = Settings.camera_distance + by
	# Nothing useful lies between her shoulder and her eyes.
	if next < 0.45:
		next = 0.0 if by < 0.0 else 0.45
	Settings.camera_distance = clampf(next, 0.0, 1.8)
	Settings.save_file()

func _physics_process(delta: float) -> void:
	quiet += delta
	if not enabled or move_vector().length() > 0.1 or jump_held() or descend_held() or close_held():
		stir()
	var held: bool = jump_held()
	_jump_edge = held and not _jump_was_held
	_jump_was_held = held

func _process(delta: float) -> void:
	if not enabled or simulated:
		return
	var stick: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if stick != Vector2.ZERO:
		add_look(stick * stick.length() * 2.8 * delta * Settings.mouse_sensitivity)

## Adds a look change in radians (x = yaw right, y = pitch down).
func add_look(amount: Vector2) -> void:
	if Settings.invert_y:
		amount.y = -amount.y
	# A mouse on a desk that somebody leans on trembles a little; that is not a wish to look about.
	if amount.length() > 0.0012:
		stir()
	_look += amount

func consume_look() -> Vector2:
	var l: Vector2 = _look
	_look = Vector2.ZERO
	return l

## x = strafe right, y = forward. Length is at most 1.
func move_vector() -> Vector2:
	if simulated:
		return sim_move
	if not enabled:
		return Vector2.ZERO
	var v: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward")
	return (v + touch_move).limit_length(1.0)

func run_held() -> bool:
	return sim_run if simulated else enabled and (touch_run or Input.is_action_pressed(&"run"))

func jump_held() -> bool:
	return sim_jump if simulated else enabled and (touch_jump or Input.is_action_pressed(&"jump"))

func jump_just_pressed() -> bool:
	return _jump_edge

func descend_held() -> bool:
	return sim_descend if simulated else enabled and (touch_descend or Input.is_action_pressed(&"descend"))

## Looking closely: through her eyes for as long as it is held.
func close_held() -> bool:
	return sim_close if simulated else enabled and Input.is_action_pressed(&"look_close")

func press_interact() -> void:
	interact_pressed.emit()

func clear_simulation() -> void:
	sim_move = Vector2.ZERO
	sim_run = false
	sim_jump = false
	sim_descend = false
	sim_close = false
	stir()
	_look = Vector2.ZERO
