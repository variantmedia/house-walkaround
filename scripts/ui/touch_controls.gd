extends CanvasLayer
## Thumb stick, look area and buttons for phones. Hidden on desktop; set
## force_visible in the editor to try it with emulated touch.

@export var force_visible: bool = false
const STICK_RADIUS: float = 90.0

var _stick_finger: int = -1
var _look_finger: int = -1
var _stick_origin: Vector2 = Vector2.ZERO
@onready var _ring: Control = $Safe/Ring
@onready var _knob: Control = $Safe/Ring/Knob
@onready var _safe: Control = $Safe

func _ready() -> void:
	visible = force_visible or OS.has_feature("mobile")
	set_process_input(visible)
	if not visible:
		return
	_ring.hide()
	_hold($Safe/Buttons/Jump, func(on: bool) -> void: InputRouter.touch_jump = on)
	_hold($Safe/Buttons/Dive, func(on: bool) -> void: InputRouter.touch_descend = on)
	($Safe/Buttons/Use as Button).pressed.connect(InputRouter.press_interact)
	($Safe/Menu as Button).pressed.connect(func() -> void: (get_node(^"../PauseMenu")).call(&"open"))
	get_viewport().size_changed.connect(_fit_safe_area)
	_fit_safe_area()

func _hold(button: Button, change: Callable) -> void:
	button.button_down.connect(change.bind(true))
	button.button_up.connect(change.bind(false))

func _fit_safe_area() -> void:
	var window: Vector2 = Vector2(DisplayServer.window_get_size())
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if window.x <= 0.0 or safe.size.x <= 0 or not OS.has_feature("mobile"):
		return
	var to_canvas: Vector2 = get_viewport().get_visible_rect().size / window
	_safe.offset_left = safe.position.x * to_canvas.x
	_safe.offset_top = safe.position.y * to_canvas.y
	_safe.offset_right = -(window.x - safe.end.x) * to_canvas.x
	_safe.offset_bottom = -(window.y - safe.end.y) * to_canvas.y

func _input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null:
		if touch.pressed:
			_press(touch)
		else:
			_release(touch.index)
		return
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if drag == null:
		return
	if drag.index == _stick_finger:
		var offset: Vector2 = (drag.position - _stick_origin).limit_length(STICK_RADIUS)
		_knob.position = _ring.size * 0.5 + offset - _knob.size * 0.5
		var v: Vector2 = offset / STICK_RADIUS
		InputRouter.touch_move = Vector2(v.x, -v.y)
		InputRouter.touch_run = v.length() > 0.96
	elif drag.index == _look_finger:
		InputRouter.add_look(drag.relative * 0.0042 * Settings.mouse_sensitivity)

func _press(touch: InputEventScreenTouch) -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	if touch.position.x < size.x * 0.42 and _stick_finger < 0:
		_stick_finger = touch.index
		_stick_origin = touch.position
		_ring.global_position = touch.position - _ring.size * 0.5
		_knob.position = (_ring.size - _knob.size) * 0.5
		_ring.show()
	elif _look_finger < 0 and not _over_button(touch.position):
		_look_finger = touch.index

func _over_button(at: Vector2) -> bool:
	for b: Node in $Safe/Buttons.get_children():
		if (b as Control).get_global_rect().has_point(at):
			return true
	return ($Safe/Menu as Control).get_global_rect().has_point(at)

func _release(finger: int) -> void:
	if finger == _stick_finger:
		_stick_finger = -1
		_ring.hide()
		InputRouter.touch_move = Vector2.ZERO
		InputRouter.touch_run = false
	elif finger == _look_finger:
		_look_finger = -1
