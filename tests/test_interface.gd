extends TestCase
## Settings, pause menu, touch controls and the underwater sound filter.

var world: Node3D
var p: Player
var menu: CanvasLayer
var touch: CanvasLayer

func before_each() -> void:
	InputRouter.clear_simulation()
	if world == null:
		world = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		touch = world.get_node(^"TouchControls") as CanvasLayer
		touch.set(&"force_visible", true)
		get_tree().root.add_child.call_deferred(world)
		await frames(2)
		p = world.get_node(^"Player") as Player
		menu = world.get_node(^"PauseMenu") as CanvasLayer
	InputRouter.simulated = false
	p.reset_to_spawn()
	await frames(20)

func _finger(index: int, at: Vector2, down: bool) -> void:
	var e: InputEventScreenTouch = InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = down
	touch.call(&"_input", e)

func _drag(index: int, at: Vector2, by: Vector2) -> void:
	var e: InputEventScreenDrag = InputEventScreenDrag.new()
	e.index = index
	e.position = at
	e.relative = by
	touch.call(&"_input", e)

func _middle(path: NodePath) -> Vector2:
	return (touch.get_node(path) as Control).get_global_rect().get_center()

func test_settings_survive_a_restart() -> void:
	var real: String = Settings.path
	var sensitivity: float = Settings.mouse_sensitivity
	Settings.path = "user://test_settings.cfg"
	Settings.persist = true
	Settings.set_preset(Settings.Preset.PERFORMANCE)
	Settings.set_graphic("vegetation", 0.2)
	Settings.mouse_sensitivity = 1.7
	Settings.commit()
	Settings.persist = false
	Settings.set_preset(Settings.Preset.HIGH)
	Settings.mouse_sensitivity = 1.0
	Settings.load_file()
	check(Settings.preset == Settings.Preset.PERFORMANCE, "preset was not restored")
	check(is_equal_approx(Settings.graphics["vegetation"], 0.2), "option was not restored")
	check(is_equal_approx(Settings.mouse_sensitivity, 1.7), "sensitivity was not restored")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	Settings.path = real
	Settings.mouse_sensitivity = sensitivity
	Settings.set_preset(Settings.Preset.BALANCED)

func test_rebinding_swaps_keys() -> void:
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_S
	Settings.rebind(&"move_forward", key)
	check(Settings.key_label(&"move_forward") == "S", "forward is " + Settings.key_label(&"move_forward"))
	check(Settings.key_label(&"move_back") == "W", "back is " + Settings.key_label(&"move_back"))
	Settings.reset_bindings()
	check(Settings.key_label(&"move_forward") == "W", "defaults were not restored")

func test_every_preset_applies() -> void:
	for i: int in Settings.PRESETS.size():
		Settings.set_preset(i as Settings.Preset)
		await frames(3)
		check(Settings.graphics == Settings.PRESETS[i], "preset %d differs" % i)
	Settings.set_preset(Settings.Preset.BALANCED)

func test_pause_menu_pauses_and_resets() -> void:
	p.global_position += Vector3(0.0, 0.0, -4.0)
	menu.call(&"open")
	check(get_tree().paused and menu.visible, "the menu did not pause the game")
	check(InputRouter.move_vector() == Vector2.ZERO, "input leaks through the menu")
	for page: String in ["Graphics", "Audio", "Controls"]:
		menu.call(&"_show_page", page)
	menu.call(&"_reset_position")
	check(not get_tree().paused and not menu.visible, "the game stayed paused")
	await frames(5)
	check(p.global_position.distance_to(Vector3(4.6, p.global_position.y, 33.5)) < 1.0, "not back at the start: %s" % p.global_position)

func test_touch_stick_look_and_jump_together() -> void:
	var start: Vector3 = p.global_position
	var yaw: float = p.rotation.y
	_finger(0, Vector2(200, 600), true)
	_drag(0, Vector2(200, 480), Vector2(0, -120))
	_finger(1, Vector2(1000, 300), true)
	_drag(1, Vector2(1040, 300), Vector2(40, 0))
	await frames(30)
	check(p.global_position.distance_to(start) > 0.8, "the stick did not move the player")
	check(absf(angle_difference(p.rotation.y, yaw)) > 0.05, "the look area did not turn the player")
	# A third finger has to work while the other two are held.
	var ground: float = p.global_position.y
	_finger(2, _middle(^"Safe/Buttons/Jump"), true)
	await frames(8)
	check(p.global_position.y > ground + 0.1, "jump did nothing while the stick was held")
	for i: int in 3:
		_finger(i, Vector2.ZERO, false)
	check(InputRouter.touch_move == Vector2.ZERO and not InputRouter.touch_jump, "fingers up, input still held")

func test_touch_released_by_the_menu() -> void:
	_finger(0, Vector2(200, 600), true)
	_drag(0, Vector2(200, 480), Vector2(0, -120))
	_finger(1, _middle(^"Safe/Menu"), true)
	check(menu.visible, "the menu button did nothing")
	menu.call(&"close")
	await frames(2)
	check(InputRouter.touch_move == Vector2.ZERO, "the stick stuck after the menu")

func test_sound_is_muffled_underwater() -> void:
	var bus: int = AudioServer.get_bus_index(&"World")
	await frames(3)
	check(not AudioServer.is_bus_effect_enabled(bus, 0), "muffled on land")
	p.teleport(Vector3(11.5, -1.6, 2.0), 0.0)
	InputRouter.simulated = true
	InputRouter.sim_descend = true
	await frames(20)
	check(AudioServer.is_bus_effect_enabled(bus, 0), "not muffled under water at %s (%s)" % [p.global_position.snappedf(0.01), p.state_name()])
	p.reset_to_spawn()
	await frames(5)
	check(not AudioServer.is_bus_effect_enabled(bus, 0), "still muffled after leaving")
