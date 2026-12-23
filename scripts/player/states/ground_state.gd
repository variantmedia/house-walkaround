class_name GroundState
extends PlayerState
## Shared walking and running movement.

## Brief gaps under the feet (stair edges, kerbs) do not count as falling.
const COYOTE_TIME: float = 0.1

var _air_time: float = 0.0

func target_speed() -> float:
	return player.walk_speed

func physics_update(delta: float) -> void:
	var depth: float = player.feet_water_depth()
	if depth > Player.SWIM_ENTER_DEPTH:
		player.change_state(&"SurfaceSwimming")
		return
	# Wading gets heavier with depth.
	var wade: float = clampf(depth / Player.SWIM_ENTER_DEPTH, 0.0, 1.0)
	var speed: float = target_speed() * lerpf(1.0, 0.42, wade)
	if player.crouching:
		speed *= 0.5
	player.accelerate_horizontal(player.wish_direction() * speed, player.ground_accel, delta)
	if _air_time < COYOTE_TIME and InputRouter.jump_just_pressed() and not player.crouching:
		player.velocity.y = player.jump_velocity * lerpf(1.0, 0.75, wade)
		player.jumped.emit()
		player.move_with_steps(delta)
		player.change_state(&"Falling")
		return
	player.velocity.y -= player.gravity * delta
	player.move_with_steps(delta)
	_air_time = 0.0 if player.is_on_floor() else _air_time + delta
	if _air_time >= COYOTE_TIME:
		_air_time = 0.0
		player.change_state(&"Falling")
		return
	var running: bool = InputRouter.run_held() and InputRouter.move_vector().y > 0.1 and wade < 0.6
	var wanted: StringName = &"Running" if running else &"Walking"
	if wanted != player.state_name():
		player.change_state(wanted)
