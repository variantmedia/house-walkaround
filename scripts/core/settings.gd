extends Node
## User preferences, graphics presets and key bindings, saved to user://settings.cfg.

signal changed

enum Preset { PERFORMANCE, BALANCED, HIGH, MOBILE }

## Where preferences live. Tests point this at a scratch file.
var path: String = "user://settings.cfg"
const PRESET_NAMES: PackedStringArray = ["Performance", "Balanced", "High Quality", "Mobile"]
const REMAPPABLE: Dictionary = {
	&"move_forward": "Forward", &"move_back": "Back", &"move_left": "Left", &"move_right": "Right",
	&"run": "Run", &"jump": "Jump / swim up", &"descend": "Crouch / swim down", &"interact": "Interact",
	&"look_close": "Look closely",
}
## What each preset switches. Scenes read these through the graphics dictionary.
const PRESETS: Dictionary = {
	Preset.PERFORMANCE: {
		"render_scale": 0.7, "shadow_size": 2048, "shadow_distance": 45.0, "lamp_shadows": 0,
		"sdfgi": false, "ssao": false, "ssr": false, "volumetric_fog": false, "glow": true,
		"vegetation": 0.45, "view_distance": 0.6, "msaa": 0, "fxaa": true, "caustics": true, "water": 1, "fire": 1, "plants": 0, "person": 0, "focus": false, "max_fps": 0, "eyes": false, "steady": 0, "ssil": false, "hold": false,
	},
	Preset.BALANCED: {
		"render_scale": 0.8, "shadow_size": 2048, "shadow_distance": 60.0, "lamp_shadows": 2,
		"sdfgi": false, "ssao": true, "ssr": false, "volumetric_fog": false, "glow": true,
		"vegetation": 0.75, "view_distance": 0.85, "msaa": 1, "fxaa": false, "caustics": true, "water": 2, "fire": 2, "plants": 1, "person": 1, "focus": true, "max_fps": 0, "eyes": true, "steady": 2, "ssil": false, "hold": true,
	},
	Preset.HIGH: {
		"render_scale": 0.85, "shadow_size": 4096, "shadow_distance": 90.0, "lamp_shadows": 4,
		"sdfgi": true, "ssao": true, "ssr": true, "volumetric_fog": true, "glow": true,
		"vegetation": 1.0, "view_distance": 1.0, "msaa": 1, "fxaa": false, "caustics": true, "water": 3, "fire": 3, "plants": 1, "person": 1, "focus": true, "max_fps": 0, "eyes": true, "steady": 2, "ssil": true, "hold": false,
	},
	Preset.MOBILE: {
		"render_scale": 0.7, "shadow_size": 1024, "shadow_distance": 30.0, "lamp_shadows": 0,
		"sdfgi": false, "ssao": false, "ssr": false, "volumetric_fog": false, "glow": true,
		"vegetation": 0.35, "view_distance": 0.5, "msaa": 1, "fxaa": false, "caustics": true, "water": 0, "fire": 0, "plants": 0, "person": 0, "focus": false, "max_fps": 60, "eyes": false, "steady": 0, "ssil": false, "hold": false,
	},
}
const BUSES: PackedStringArray = ["Master", "Ambience", "Water", "Effects"]

var preset: Preset = Preset.BALANCED
var graphics: Dictionary = {}
var fps_cap: int = 0
## The sharpest that Pace lets the picture be drawn just now. 1 leaves it to the setting.
var scale_limit: float = 1.0
var fullscreen: bool = false
var mouse_sensitivity: float = 1.0
var invert_y: bool = false
var head_bob: bool = true
var footsteps: bool = true
var field_of_view: float = 62.0
## How far back you watch her from: 1 is usual, 0 sees through her eyes.
var camera_distance: float = 1.0
var volumes: Dictionary = {"Master": 0.9, "Ambience": 0.8, "Water": 0.8, "Effects": 0.8}
## Whether the view comes round to her face when she sits by a fire and nothing is touched.
var portraits: bool = true
## The view comes round by itself to show what she does on E.
var guided_view: bool = true
## Tests and the benchmark turn this off so they never touch saved preferences.
var persist: bool = true

func _ready() -> void:
	if OS.has_feature("mobile"):
		preset = Preset.MOBILE
	load_file()
	if graphics.is_empty():
		graphics = PRESETS[preset].duplicate()
	apply_window()
	apply_audio()

func set_preset(value: Preset) -> void:
	preset = value
	graphics = PRESETS[value].duplicate()
	commit()

func set_graphic(key: String, value: Variant) -> void:
	graphics[key] = value
	commit()

## Applies everything and saves.
func commit() -> void:
	apply_window()
	apply_audio()
	changed.emit()
	save_file()

func _temporal() -> Viewport.Scaling3DMode:
	var device: RenderingDevice = RenderingServer.get_rendering_device()
	if device != null and device.has_feature(RenderingDevice.SUPPORTS_METALFX_TEMPORAL):
		return Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
	return Viewport.SCALING_3D_MODE_FSR2

## How many dots are drawn.
func apply_scale() -> void:
	var viewport: Viewport = get_viewport()
	var scale: float = minf(graphics["render_scale"], scale_limit)
	# MetalFX can only fill in so much. Asked for more, Godot would change to FSR 2, which is far slower.
	if viewport.scaling_3d_mode == Viewport.SCALING_3D_MODE_METALFX_TEMPORAL:
		scale = maxf(scale, RenderingServer.get_rendering_device().limit_get(RenderingDevice.LIMIT_METALFX_TEMPORAL_SCALER_MIN_SCALE) / 1.0e6 + 0.001)
	viewport.scaling_3d_scale = scale

## On a 120 Hz screen a game that manages 70 to 90 shows some pictures for twice as long as others, which looks rougher
## than an even 60. A slower screen keeps the time itself, and a limit on top would only get out of step with it.
func _frame_limit() -> int:
	if fps_cap > 0:
		return fps_cap
	if graphics.get("hold", false) and DisplayServer.screen_get_refresh_rate() > Pace.RATE * 1.25:
		return Pace.RATE
	return int(graphics["max_fps"])

func apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var viewport: Viewport = get_viewport()
	# FSR needs the Forward+ renderer; the Mobile renderer scales bilinearly.
	var forward: bool = RenderingServer.get_current_rendering_method() == "forward_plus"
	# Smoothing over several frames holds thin rails, panel grooves and hair still while the view moves, which edge
	# smoothing within one frame can't. 1 is Godot's own; 2 also sharpens as it goes, with Apple's MetalFX where there is one.
	var steady: int = int(graphics.get("steady", 0)) if forward else 0
	viewport.scaling_3d_mode = _temporal() if steady == 2 else Viewport.SCALING_3D_MODE_FSR if forward else Viewport.SCALING_3D_MODE_BILINEAR
	apply_scale()
	viewport.use_taa = steady == 1
	# At its sharpest it draws a dark outline round every thin edge.
	viewport.fsr_sharpness = 0.2 if int(graphics["person"]) == 0 else 0.7
	viewport.msaa_3d = Viewport.MSAA_DISABLED if steady != 0 else int(graphics["msaa"]) as Viewport.MSAA
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if graphics["fxaa"] and steady == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.positional_shadow_atlas_size = graphics["shadow_size"]
	RenderingServer.directional_shadow_atlas_set_size(graphics["shadow_size"], true)
	viewport.mesh_lod_threshold = 1.0 if preset == Preset.HIGH else 2.0
	Engine.max_fps = _frame_limit()
	# A film is made at the size it was started with.
	if not OS.has_feature("mobile") and not OS.has_feature("movie"):
		var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
		var is_full: bool = mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		if fullscreen != is_full:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)

func apply_audio() -> void:
	for bus: String in volumes:
		var i: int = AudioServer.get_bus_index(bus)
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(volumes[bus], 0.0001)))

func key_label(action: StringName) -> String:
	for e: InputEvent in InputMap.action_get_events(action):
		var k: InputEventKey = e as InputEventKey
		if k != null:
			return OS.get_keycode_string(k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode)
		var m: InputEventMouseButton = e as InputEventMouseButton
		if m != null:
			return {MOUSE_BUTTON_LEFT: "Left mouse", MOUSE_BUTTON_RIGHT: "Right mouse", MOUSE_BUTTON_MIDDLE: "Middle mouse"}.get(m.button_index, "Mouse %d" % m.button_index)
	return "-"

## Replaces the keyboard or mouse binding of an action, keeping gamepad bindings.
## A key already used by another action is swapped so that nothing goes unbound.
func rebind(action: StringName, event: InputEvent) -> void:
	var old: InputEvent = _desktop_event(action)
	for other: StringName in REMAPPABLE:
		if other != action and InputMap.action_has_event(other, event):
			_replace_desktop(other, old)
	_replace_desktop(action, event)
	commit()

func reset_bindings() -> void:
	InputMap.load_from_project_settings()
	commit()

func _desktop_event(action: StringName) -> InputEvent:
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventKey or e is InputEventMouseButton:
			return e
	return null

func _replace_desktop(action: StringName, event: InputEvent) -> void:
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventKey or e is InputEventMouseButton:
			InputMap.action_erase_event(action, e)
	if event != null:
		InputMap.action_add_event(action, event)

func save_file() -> void:
	if not persist:
		return
	var f: ConfigFile = ConfigFile.new()
	f.set_value("graphics", "preset", preset)
	f.set_value("graphics", "options", graphics)
	f.set_value("graphics", "fps_cap", fps_cap)
	f.set_value("graphics", "fullscreen", fullscreen)
	f.set_value("graphics", "field_of_view", field_of_view)
	f.set_value("controls", "sensitivity", mouse_sensitivity)
	f.set_value("controls", "invert_y", invert_y)
	f.set_value("controls", "camera_distance", camera_distance)
	f.set_value("comfort", "head_bob", head_bob)
	f.set_value("comfort", "footsteps", footsteps)
	f.set_value("comfort", "portraits", portraits)
	f.set_value("comfort", "guided_view", guided_view)
	f.set_value("audio", "volumes", volumes)
	for action: StringName in REMAPPABLE:
		f.set_value("bindings", action, _desktop_event(action))
	var err: Error = f.save(path)
	if err != OK:
		push_warning("Could not save settings: " + error_string(err))

func load_file() -> void:
	var f: ConfigFile = ConfigFile.new()
	if f.load(path) != OK:
		return
	preset = clampi(f.get_value("graphics", "preset", preset), 0, PRESETS.size() - 1) as Preset
	graphics = PRESETS[preset].duplicate()
	# Merge, so files from older versions still get new options.
	graphics.merge(f.get_value("graphics", "options", {}), true)
	fps_cap = f.get_value("graphics", "fps_cap", 0)
	fullscreen = f.get_value("graphics", "fullscreen", false)
	field_of_view = f.get_value("graphics", "field_of_view", field_of_view)
	mouse_sensitivity = f.get_value("controls", "sensitivity", 1.0)
	invert_y = f.get_value("controls", "invert_y", false)
	camera_distance = clampf(f.get_value("controls", "camera_distance", 1.0), 0.0, 1.8)
	head_bob = f.get_value("comfort", "head_bob", true)
	footsteps = f.get_value("comfort", "footsteps", true)
	portraits = f.get_value("comfort", "portraits", true)
	guided_view = f.get_value("comfort", "guided_view", true)
	volumes.merge(f.get_value("audio", "volumes", {}), true)
	for action: StringName in REMAPPABLE:
		var e: InputEvent = f.get_value("bindings", action, null) as InputEvent
		if e != null:
			_replace_desktop(action, e)
