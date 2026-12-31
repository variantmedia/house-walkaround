extends CanvasLayer
## Pause menu with graphics, audio and controls pages, built from Settings.

const PAGES: PackedStringArray = ["Graphics", "Audio", "Controls"]
const TOGGLES: Dictionary = {
	"ssao": "Ambient occlusion", "ssr": "Screen reflections", "sdfgi": "Global illumination", "ssil": "Light off nearby things",
	"volumetric_fog": "Volumetric fog", "caustics": "Pool caustics", "glow": "Glow",
	"focus": "Soft background", "hold": "Keep an even 60 (softer when busy)",
}

var _listening: StringName = &""
var _listening_button: Button
@onready var _main: VBoxContainer = $Shade/Center/Panel/Margin/Row/Main
@onready var _page: VBoxContainer = $Shade/Center/Panel/Margin/Row/Scroll/Page
@onready var _scroll: ScrollContainer = $Shade/Center/Panel/Margin/Row/Scroll

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	_button(_main, "Resume", close)
	for p: String in PAGES:
		_button(_main, p, _show_page.bind(p))
	_button(_main, "Reset position", _reset_position)
	_button(_main, "Fullscreen", _toggle_fullscreen)
	_button(_main, "Quit", func() -> void: get_tree().quit())
	_scroll.hide()
	var scripted: bool = DisplayServer.get_name() == "headless" or InputRouter.simulated or OS.get_cmdline_user_args().has("--no-intro")
	if not scripted and not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _notification(what: int) -> void:
	# Leaving the window should never leave the player walking on their own.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not visible and not InputRouter.simulated:
		if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--no-intro"):
			open()

func _input(event: InputEvent) -> void:
	if _listening != &"":
		_capture_binding(event)
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if visible:
			close()
		else:
			open()
	elif event.is_action_pressed(&"fullscreen"):
		_toggle_fullscreen()

func open() -> void:
	show()
	_scroll.hide()
	InputRouter.enabled = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(_main.get_child(1) as Button).grab_focus()

func close() -> void:
	_listening = &""
	hide()
	get_tree().paused = false
	InputRouter.enabled = true
	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _reset_position() -> void:
	close()
	(get_tree().get_first_node_in_group(&"player") as Player).reset_to_spawn()

func _toggle_fullscreen() -> void:
	Settings.fullscreen = not Settings.fullscreen
	Settings.commit()

func _show_page(page: String) -> void:
	for c: Node in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	_scroll.show()
	match page:
		"Graphics":
			_graphics_page()
		"Audio":
			for bus: String in Settings.BUSES:
				_slider(bus, 0.0, 1.0, Settings.volumes[bus], func(v: float) -> void:
					Settings.volumes[bus] = v
					Settings.commit())
			_check("Footsteps", Settings.footsteps, func(on: bool) -> void:
				Settings.footsteps = on
				Settings.commit())
		"Controls":
			_controls_page()

func _graphics_page() -> void:
	var names: PackedStringArray = Settings.PRESET_NAMES
	_choice("Preset", names, Settings.preset, func(i: int) -> void:
		Settings.set_preset(i as Settings.Preset)
		_show_page.call_deferred("Graphics"))
	_choice("Frame limit", ["Automatic", "30", "60", "120"], [0, 30, 60, 120].find(Settings.fps_cap), func(i: int) -> void:
		Settings.fps_cap = [0, 30, 60, 120][i]
		Settings.commit())
	_slider("Render scale (at most)" if Settings.graphics.get("hold", false) else "Render scale", 0.4, 1.0, Settings.graphics["render_scale"], func(v: float) -> void: Settings.set_graphic("render_scale", v))
	_choice("Smoothing", ["Edges only", "Steady", "Steady and sharp"], int(Settings.graphics.get("steady", 0)), func(i: int) -> void: Settings.set_graphic("steady", i))
	_slider("Vegetation", 0.1, 1.0, Settings.graphics["vegetation"], func(v: float) -> void: Settings.set_graphic("vegetation", v))
	_slider("Draw distance", 0.4, 1.3, Settings.graphics["view_distance"], func(v: float) -> void: Settings.set_graphic("view_distance", v))
	_slider("Field of view", 45.0, 85.0, Settings.field_of_view, func(v: float) -> void:
		Settings.field_of_view = v
		Settings.commit())
	_choice("Lamp shadows", ["None", "2 lamps", "4 lamps", "6 lamps"], [0, 2, 4, 6].find(int(Settings.graphics["lamp_shadows"])), func(i: int) -> void: Settings.set_graphic("lamp_shadows", [0, 2, 4, 6][i]))
	_choice("Water detail", ["Phone", "Low", "Medium", "High"], int(Settings.graphics["water"]), func(i: int) -> void: Settings.set_graphic("water", i))
	_choice("Fire detail", ["Phone", "Low", "Medium", "High"], int(Settings.graphics["fire"]), func(i: int) -> void: Settings.set_graphic("fire", i))
	_choice("Plant detail", ["Simple", "Full"], int(Settings.graphics.get("plants", 1)), func(i: int) -> void: Settings.set_graphic("plants", i))
	_choice("Person detail", ["Simple", "Full"], int(Settings.graphics.get("person", 1)), func(i: int) -> void: Settings.set_graphic("person", i))
	for key: String in TOGGLES:
		_check(TOGGLES[key], Settings.graphics[key], func(on: bool) -> void: Settings.set_graphic(key, on))

func _controls_page() -> void:
	_slider("Sensitivity", 0.2, 3.0, Settings.mouse_sensitivity, func(v: float) -> void:
		Settings.mouse_sensitivity = v
		Settings.commit())
	_slider("Camera distance", 0.0, 1.8, Settings.camera_distance, func(v: float) -> void:
		Settings.camera_distance = 0.0 if v < 0.45 else v
		Settings.commit())
	_check("Invert vertical look", Settings.invert_y, func(on: bool) -> void:
		Settings.invert_y = on
		Settings.commit())
	_check("Head bob", Settings.head_bob, func(on: bool) -> void:
		Settings.head_bob = on
		Settings.commit())
	_check("Fireside close-up", Settings.portraits, func(on: bool) -> void:
		Settings.portraits = on
		Settings.commit())
	_check("Guided camera", Settings.guided_view, func(on: bool) -> void:
		Settings.guided_view = on
		Settings.commit())
	for action: StringName in Settings.REMAPPABLE:
		var row: HBoxContainer = _row(Settings.REMAPPABLE[action])
		var b: Button = Button.new()
		b.text = Settings.key_label(action)
		b.custom_minimum_size.x = 210.0
		b.pressed.connect(func() -> void:
			_listening = action
			_listening_button = b
			b.text = "Press a key")
		row.add_child(b)
	_button(_page, "Restore default keys", func() -> void:
		Settings.reset_bindings()
		_show_page("Controls"))

func _capture_binding(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	var click: InputEventMouseButton = event as InputEventMouseButton
	if key != null and key.pressed:
		get_viewport().set_input_as_handled()
		if key.physical_keycode != KEY_ESCAPE:
			var clean: InputEventKey = InputEventKey.new()
			clean.physical_keycode = key.physical_keycode
			Settings.rebind(_listening, clean)
	elif click != null and click.pressed:
		get_viewport().set_input_as_handled()
		var clean_click: InputEventMouseButton = InputEventMouseButton.new()
		clean_click.button_index = click.button_index
		Settings.rebind(_listening, clean_click)
	else:
		return
	_listening = &""
	_show_page("Controls")

func _row(text: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var l: Label = Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	_page.add_child(row)
	return row

func _button(parent: Node, text: String, action: Callable) -> void:
	var b: Button = Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(action)
	parent.add_child(b)

func _slider(text: String, low: float, high: float, value: float, changed: Callable) -> void:
	var row: HBoxContainer = _row(text)
	var s: HSlider = HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = (high - low) / 40.0
	s.value = value
	s.custom_minimum_size = Vector2(210.0, 28.0)
	s.value_changed.connect(changed)
	row.add_child(s)

func _check(text: String, value: bool, changed: Callable) -> void:
	var c: CheckButton = CheckButton.new()
	c.text = text
	c.button_pressed = value
	c.toggled.connect(changed)
	_page.add_child(c)

func _choice(text: String, options: PackedStringArray, selected: int, changed: Callable) -> void:
	var row: HBoxContainer = _row(text)
	var o: OptionButton = OptionButton.new()
	for option: String in options:
		o.add_item(option)
	o.selected = selected
	o.custom_minimum_size.x = 210.0
	o.item_selected.connect(changed)
	row.add_child(o)
