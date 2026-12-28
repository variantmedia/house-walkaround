extends SceneTree
## Writes engine settings and the input map into project.godot.
## Run once after changing it: godot --headless --path . -s tools/setup_project.gd

func _key(code: Key) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	return e

func _pad(button: JoyButton) -> InputEventJoypadButton:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.button_index = button
	return e

func _click(button: MouseButton) -> InputEventMouseButton:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = button
	return e

func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e: InputEventJoypadMotion = InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e

func _action(action: String, events: Array, deadzone: float = 0.2) -> void:
	ProjectSettings.set_setting("input/" + action, {"deadzone": deadzone, "events": events})

func _initialize() -> void:
	var s: Dictionary = {
		"application/config/description": "An evening at a hilltop stone cottage.",
		"application/run/main_scene": "res://scenes/main.tscn",
		"application/config/icon": "res://ui/icon.svg",
		"autoload/InputRouter": "*res://scripts/core/input_router.gd",
		"autoload/Settings": "*res://scripts/core/settings.gd",
		"display/window/size/viewport_width": 1600,
		"display/window/size/viewport_height": 900,
		"display/window/stretch/mode": "canvas_items",
		"display/window/stretch/aspect": "expand",
		"display/window/handheld/orientation": 4,
		"rendering/renderer/rendering_method": "forward_plus",
		"rendering/renderer/rendering_method.mobile": "mobile",
		"rendering/textures/vram_compression/import_etc2_astc": true,
		"rendering/textures/vram_compression/import_s3tc_bptc": true,
		"rendering/lights_and_shadows/directional_shadow/size": 4096,
		"rendering/lights_and_shadows/directional_shadow/size.mobile": 2048,
		"rendering/lights_and_shadows/positional_shadow/atlas_size": 4096,
		"rendering/lights_and_shadows/positional_shadow/atlas_size.mobile": 2048,
		"rendering/reflections/reflection_atlas/reflection_size": 256,
		"rendering/occlusion_culling/use_occlusion_culling": true,
		"rendering/textures/default_filters/anisotropic_filtering_level": 3,
		"rendering/environment/volumetric_fog/volume_size": 64,
		"rendering/environment/volumetric_fog/volume_depth": 64,
		"rendering/limits/cluster_builder/max_clustered_elements": 512,
		"physics/common/physics_ticks_per_second": 60,
		"physics/common/physics_interpolation": true,
		"physics/3d/physics_engine": "Jolt Physics",
		"layer_names/3d_physics/layer_1": "world",
		"layer_names/3d_physics/layer_2": "interact",
		"layer_names/3d_physics/layer_3": "player",
		"debug/gdscript/warnings/untyped_declaration": 1,
		"input_devices/pointing/emulate_touch_from_mouse": false,
		"input_devices/pointing/emulate_mouse_from_touch": true,
	}
	s["shader_globals/plants_live"] = {"type": "float", "value": 0.0}
	s["shader_globals/plant_touch"] = {"type": "vec4", "value": Vector4(0, 0, 10.24, -100)}
	s["shader_globals/wind_strength"] = {"type": "float", "value": 1.0}
	s["shader_globals/water_quality"] = {"type": "float", "value": 2.0}
	s["shader_globals/caustics_on"] = {"type": "float", "value": 1.0}
	s["shader_globals/game_time"] = {"type": "float", "value": 0.0}
	for k: String in s:
		ProjectSettings.set_setting(k, s[k])
	_action("move_forward", [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_action("move_back", [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_action("move_left", [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_action("move_right", [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_action("look_up", [_axis(JOY_AXIS_RIGHT_Y, -1.0)], 0.12)
	_action("look_down", [_axis(JOY_AXIS_RIGHT_Y, 1.0)], 0.12)
	_action("look_left", [_axis(JOY_AXIS_RIGHT_X, -1.0)], 0.12)
	_action("look_right", [_axis(JOY_AXIS_RIGHT_X, 1.0)], 0.12)
	_action("run", [_key(KEY_SHIFT), _pad(JOY_BUTTON_LEFT_STICK)])
	_action("jump", [_key(KEY_SPACE), _pad(JOY_BUTTON_A)])
	_action("descend", [_key(KEY_CTRL), _key(KEY_C), _pad(JOY_BUTTON_B)])
	_action("interact", [_key(KEY_E), _pad(JOY_BUTTON_X)])
	_action("look_close", [_click(MOUSE_BUTTON_RIGHT), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.4)
	_action("zoom_in", [_click(MOUSE_BUTTON_WHEEL_UP), _pad(JOY_BUTTON_DPAD_UP)])
	_action("zoom_out", [_click(MOUSE_BUTTON_WHEEL_DOWN), _pad(JOY_BUTTON_DPAD_DOWN)])
	_action("pause", [_key(KEY_ESCAPE), _pad(JOY_BUTTON_START)])
	_action("debug_overlay", [_key(KEY_F3)])
	_action("fullscreen", [_key(KEY_F11)])
	_action("record", [_key(KEY_R)])
	var err: Error = ProjectSettings.save()
	print("project.godot saved: ", error_string(err))
	quit()
