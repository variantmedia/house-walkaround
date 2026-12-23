extends PlayerState

func enter(_previous: StringName) -> void:
	player.set_swim_shape(true)

func exit(next: StringName) -> void:
	if next != &"Underwater":
		player.set_swim_shape(false)

func physics_update(delta: float) -> void:
	var water: WaterVolume = player.water
	if water == null:
		player.change_state(&"Falling")
		return
	# Stand up where the bottom is close enough.
	var bottom: float = player.floor_height_below()
	if water.surface_y - bottom < Player.SWIM_EXIT_DEPTH:
		player.stand_on(bottom)
		player.change_state(&"Walking")
		return
	var looking_down: bool = player.pitch < -0.6 and InputRouter.move_vector().y > 0.4
	if InputRouter.descend_held() or looking_down:
		player.velocity.y = minf(player.velocity.y, -1.4)
		player.velocity += player.camera_forward() * 0.4
		player.change_state(&"Underwater")
		return
	if InputRouter.jump_just_pressed() and player.try_climb_out():
		return
	var speed: float = player.swim_speed * (1.45 if InputRouter.run_held() else 1.0)
	player.accelerate_horizontal(player.wish_direction() * speed, player.swim_accel, delta)
	# A damped spring keeps the eyes just above the surface, with a slow bob.
	var bob: float = sin(Time.get_ticks_msec() * 0.0016) * 0.025
	var rest_y: float = water.surface_y - Player.EYE_HEIGHT + Player.FLOAT_EYE_CLEARANCE + bob
	player.velocity.y += ((rest_y - player.global_position.y) * 16.0 - player.velocity.y * 6.0) * delta
	player.move_and_slide()
	player.refresh_water()
	if player.water == null:
		player.change_state(&"Falling")
	elif player.eye_water_depth() > 0.25:
		player.change_state(&"Underwater")
