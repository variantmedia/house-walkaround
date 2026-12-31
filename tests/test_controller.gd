extends TestCase
## Controller, swimming, slide and seat behaviour on the grey-box course.

var course: TestCourse
var p: Player

func before_each() -> void:
	if course != null:
		course.queue_free()
		await frames(1)
	InputRouter.clear_simulation()
	course = (load("res://tests/test_course.tscn") as PackedScene).instantiate()
	add_child(course)
	p = course.player
	await frames(20)

func _place(at: Vector3, yaw: float = 0.0, pitch: float = 0.0) -> void:
	p.teleport(at, yaw, pitch)
	await frames(4)

func _is(state: StringName) -> Callable:
	return func() -> bool: return p.state_name() == state

func test_stands_on_floor() -> void:
	check(p.state_name() == &"Walking", "state is %s" % p.state_name())
	check(absf(p.global_position.y) < 0.03, "feet at %.3f" % p.global_position.y)

func test_jog_and_run_speeds() -> void:
	InputRouter.sim_move = Vector2(0, 1)
	await frames(40)
	check(absf(-p.velocity.z - p.jog_speed) < 0.15, "jogging at %.2f" % -p.velocity.z)
	InputRouter.sim_run = true
	await frames(40)
	check(p.state_name() == &"Running", "state is %s" % p.state_name())
	check(absf(-p.velocity.z - p.run_speed) < 0.2, "run speed %.2f" % -p.velocity.z)
	# A light push of the stick is still a walk, and so is a crouch, however hard it is pushed.
	InputRouter.sim_run = false
	InputRouter.sim_move = Vector2(0, 0.5)
	await frames(60)
	check(-p.velocity.z > 1.2 and -p.velocity.z < 1.8, "half a push goes at %.2f" % -p.velocity.z)
	InputRouter.sim_move = Vector2(0, 1)
	InputRouter.sim_descend = true
	await frames(60)
	check(-p.velocity.z < 0.9, "crouching at %.2f" % -p.velocity.z)

func test_wall_blocks() -> void:
	await _place(Vector3(0, 0.05, -7))
	InputRouter.sim_move = Vector2(0, 1)
	InputRouter.sim_run = true
	await frames(120)
	check(p.global_position.z > -9.7, "went through the wall to z %.2f" % p.global_position.z)

func test_jump_goes_up_and_lands() -> void:
	InputRouter.sim_jump = true
	check(await until(_is(&"Falling"), 10), "never left the ground")
	InputRouter.sim_jump = false
	var top: Array[float] = [0.0]
	var landed: bool = await until(func() -> bool:
		top[0] = maxf(top[0], p.global_position.y)
		return p.state_name() == &"Walking", 120)
	check(landed, "never landed")
	check(top[0] > 0.55 and top[0] < 0.95, "jump height %.2f" % top[0])

func test_climbs_stairs() -> void:
	await _place(Vector3(-6, 0.05, -2.5))
	InputRouter.sim_move = Vector2(0, 1)
	await until(func() -> bool: return p.global_position.z < -8.5, 400)
	check(p.global_position.y > 2.1, "only reached y %.2f" % p.global_position.y)

func test_descends_stairs_without_falling() -> void:
	await _place(Vector3(-6, 2.2, -8.5), PI)
	InputRouter.sim_move = Vector2(0, 1)
	var air: Array[int] = [0]
	await until(func() -> bool:
		if p.state_name() == &"Falling":
			air[0] += 1
		return p.global_position.z > -3.0, 400)
	check(p.global_position.y < 0.1, "ended at y %.2f" % p.global_position.y)
	check(air[0] < 12, "spent %d frames in the air" % air[0])

func test_climbs_ramp() -> void:
	await _place(Vector3(-10, 0.05, -2.5))
	InputRouter.sim_move = Vector2(0, 1)
	await until(func() -> bool: return p.global_position.z < -7.5, 300)
	check(p.global_position.y > 1.0, "reached y %.2f" % p.global_position.y)

func test_running_into_pool_swims() -> void:
	await _place(Vector3(3, 0.05, 0), -PI * 0.5)
	var splash: Array[float] = [0.0]
	p.splashed.connect(func(s: float) -> void: splash[0] = s)
	InputRouter.sim_move = Vector2(0, 1)
	InputRouter.sim_run = true
	await until(func() -> bool: return p.global_position.x > 8.5, 300)
	InputRouter.clear_simulation()
	check(await until(_is(&"SurfaceSwimming"), 240), "state is %s" % p.state_name())
	check(splash[0] > 0.0, "no splash")
	await frames(150)
	check(absf(p.eye_water_depth() + Player.FLOAT_EYE_CLEARANCE) < 0.06, "floats with eyes at %.2f" % -p.eye_water_depth())

func test_dive_and_surface() -> void:
	await _place(Vector3(11, -1.2, -1))
	check(await until(_is(&"SurfaceSwimming"), 200), "not swimming")
	InputRouter.sim_descend = true
	check(await until(_is(&"Underwater"), 60), "did not dive")
	await frames(90)
	check(p.eye_water_depth() > 0.9, "only %.2f m deep" % p.eye_water_depth())
	check(p.global_position.y + 0.77 > -3.05, "went through the pool floor")
	InputRouter.sim_descend = false
	InputRouter.sim_jump = true
	check(await until(_is(&"SurfaceSwimming"), 240), "did not surface")

func test_look_down_swims_down() -> void:
	await _place(Vector3(11, -1.2, 2), 0.0, 0.0)
	await until(_is(&"SurfaceSwimming"), 200)
	p.pitch = -1.0
	InputRouter.sim_move = Vector2(0, 1)
	check(await until(_is(&"Underwater"), 60), "looking down and swimming did not dive")

func test_idle_diver_floats_up() -> void:
	await _place(Vector3(11, -2.6, -2))
	check(await until(_is(&"Underwater"), 30), "state is %s" % p.state_name())
	check(await until(_is(&"SurfaceSwimming"), 900), "never floated up")

func test_climb_out_with_interact() -> void:
	await _place(Vector3(13.4, -1.4, 0), -PI * 0.5)
	await until(_is(&"SurfaceSwimming"), 200)
	await frames(60)
	InputRouter.press_interact()
	await frames(5)
	check(p.state_name() == &"Walking", "state is %s" % p.state_name())
	check(p.global_position.y > -0.05 and p.global_position.x > 14.0, "ended at %s" % p.global_position)

func test_walk_out_by_steps() -> void:
	await _place(Vector3(8, -1.4, -1), PI)
	await until(_is(&"SurfaceSwimming"), 200)
	InputRouter.sim_move = Vector2(0, 1)
	check(await until(func() -> bool: return p.global_position.z > 6.0, 900), "stuck at %s in %s" % [p.global_position, p.state_name()])
	check(p.state_name() == &"Walking" and p.global_position.y > -0.05, "ended at %s" % p.global_position)

func test_walk_in_by_steps() -> void:
	await _place(Vector3(8, 0.05, 6.5))
	InputRouter.sim_move = Vector2(0, 1)
	check(await until(_is(&"SurfaceSwimming"), 600), "never started swimming, at %s" % p.global_position)

func test_slide_ride_ends_in_water() -> void:
	await _place(Vector3(17, 0.05, 9))
	p.ride_slide(course.slide)
	check(p.state_name() == &"SlideRiding", "did not start")
	var worst: Array[float] = [0.0]
	var done: bool = await until(func() -> bool:
		if p.state_name() == &"SlideRiding":
			var near: Vector3 = course.slide.curve.get_closest_point(p.global_position)
			worst[0] = maxf(worst[0], near.distance_to(p.global_position))
		return p.state_name() == &"SurfaceSwimming", 900)
	check(done, "ended in %s at %s" % [p.state_name(), p.global_position])
	check(worst[0] < 0.2, "left the flume by %.2f m" % worst[0])
	check(course.pool.contains(p.global_position + Vector3.UP * 0.5, 1.0), "not in the pool")

func test_seat() -> void:
	await _place(Vector3(-2, 0.05, 4.5), PI)
	p.sit(course.seat)
	await frames(40)
	check(p.state_name() == &"Seated", "state is %s" % p.state_name())
	InputRouter.press_interact()
	await frames(20)
	check(p.state_name() == &"Walking" and absf(p.global_position.y) < 0.05, "stood at %s" % p.global_position)

func test_door_blocks_then_opens() -> void:
	await _place(Vector3(3.5, 0.05, 6.5), PI)
	check(p._prompt == "Open door", "prompt was '%s'" % p._prompt)
	InputRouter.sim_move = Vector2(0, 1)
	await frames(90)
	check(p.global_position.z < 7.9, "walked through a closed door")
	InputRouter.sim_move = Vector2.ZERO
	course.door.open_angle = -1.65
	InputRouter.press_interact()
	await frames(70)
	InputRouter.sim_move = Vector2(0, 1)
	await frames(60)
	check(p.global_position.z > 8.4, "open door still blocks at z %.2f" % p.global_position.z)

func test_crouch() -> void:
	InputRouter.sim_descend = true
	await frames(30)
	check(p.crouching, "not crouching")
	InputRouter.sim_descend = false
	await frames(30)
	check(not p.crouching, "still crouching")

func test_falls_out_of_world_resets() -> void:
	p.global_position = Vector3(200, -20, 0)
	await frames(5)
	check(p.global_position.length() < 1.0, "not reset: %s" % p.global_position)
