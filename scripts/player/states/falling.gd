extends PlayerState

var _fall_speed: float = 0.0

func enter(_previous: StringName) -> void:
	_fall_speed = 0.0

func physics_update(delta: float) -> void:
	player.accelerate_horizontal(player.wish_direction() * player.air_speed(), player.air_accel, delta)
	player.velocity.y = maxf(player.velocity.y - player.gravity * delta, -30.0)
	_fall_speed = maxf(_fall_speed, -player.velocity.y)
	var was_dry: bool = player.feet_water_depth() < 0.0
	player.move_and_slide()
	player.refresh_water()
	var depth: float = player.feet_water_depth()
	if was_dry and depth > 0.0 and _fall_speed > 1.5:
		player.splashed.emit(clampf(_fall_speed / 8.0, 0.2, 1.0))
	if depth > Player.SWIM_ENTER_DEPTH and player.eye_water_depth() < 0.10 and player.velocity.y < -1.2 and not player.is_on_floor():
		# Right under, if she came down hard enough: the water only begins to hold her.
		player.velocity *= exp(-3.2 * delta)
	elif depth > Player.SWIM_ENTER_DEPTH:
		# Water takes most of the energy out of the fall but lets you plunge.
		player.velocity *= 0.55
		player.change_state(&"Underwater" if player.eye_water_depth() > 0.0 else &"SurfaceSwimming")
	elif player.is_on_floor():
		player.landed.emit(_fall_speed)
		player.change_state(&"Walking")
