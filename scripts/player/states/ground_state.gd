class_name GroundState
extends PlayerState
## Shared walking and running movement.

## Brief gaps under the feet (stair edges, kerbs) do not count as falling.
const COYOTE_TIME: float = 0.1
## Rolling slowly over the edge of a stair takes longer than that, but the next tread is right there.
const EDGE_TIME: float = 0.4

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
	if player.person != null:
		speed *= lerpf(1.0, 0.56, player.person.on_stairs())
	var was: Vector2 = Vector2(player.velocity.x, player.velocity.z)
	player.accelerate_horizontal(player.wish_direction() * speed, player.ground_accel, delta)
	# A person needs a stride or two to reach a run, and to come out of one.
	var now: Vector2 = was.move_toward(Vector2(player.velocity.x, player.velocity.z), player.most_push * delta)
	player.velocity.x = now.x
	player.velocity.z = now.y
	if _air_time < COYOTE_TIME and InputRouter.jump_just_pressed() and not player.crouching:
		player.velocity.y = player.jump_velocity * lerpf(1.0, 0.75, wade)
		player.jumped.emit()
		player.move_with_steps(delta)
		player.change_state(&"Falling")
		return
	player.velocity.y -= player.gravity * delta
	player.move_with_steps(delta)
	player.keep_clear(delta)
	_air_time = 0.0 if player.is_on_floor() else _air_time + delta
	var near: bool = floor_gap() < Player.STEP_HEIGHT + 0.05
	if _air_time >= (EDGE_TIME if near else COYOTE_TIME):
		_air_time = 0.0
		player.change_state(&"Falling")
		return
	var running: bool = InputRouter.run_held() and InputRouter.move_vector().length() > 0.3 and wade < 0.6
	var wanted: StringName = &"Running" if running else &"Walking"
	if wanted != player.state_name():
		player.change_state(wanted)

## How far the feet are above the floor under them.
func floor_gap() -> float:
	return player.global_position.y - player.floor_height_below()
