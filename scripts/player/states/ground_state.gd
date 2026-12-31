class_name GroundState
extends PlayerState
## Shared jogging and running movement.

## Brief gaps under the feet (stair edges, kerbs) do not count as falling.
const COYOTE_TIME: float = 0.1
## Rolling slowly over the edge of a stair takes longer than that, but the next tread is right there.
const EDGE_TIME: float = 0.4

var _air_time: float = 0.0

func target_speed() -> float:
	return player.jog_speed

## Stairs a second.
func stairs() -> float:
	return player.jog_stairs

func physics_update(delta: float) -> void:
	var depth: float = player.feet_water_depth()
	if depth > Player.SWIM_ENTER_DEPTH:
		player.change_state(&"SurfaceSwimming")
		return
	var wish: Vector3 = player.wish_direction()
	var speed: float = player.walk_speed if player.on_errand() or player.crouching else target_speed()
	if player.crouching:
		speed *= 0.5
	# Wading gets heavier with depth, and nobody jogs far into water: from the shins up she is walking.
	var wade: float = clampf(depth / Player.SWIM_ENTER_DEPTH, 0.0, 1.0)
	speed = lerpf(speed, minf(speed, player.walk_speed) * 0.42, sqrt(wade))
	if player.person != null:
		speed = lerpf(speed, minf(speed * 0.56, stairs() * player.person.gait.tread), player.person.minds_stairs())
	var was: Vector2 = Vector2(player.velocity.x, player.velocity.z)
	player.accelerate_horizontal(wish * speed, player.ground_accel, delta)
	# A person needs a stride or two to reach a run, and to come out of one.
	var next: Vector2 = Vector2(player.velocity.x, player.velocity.z)
	# Only setting off or straight on: a corner needs all the push she has.
	var gathers: bool = next.length() > was.length() and (was.length() < 0.3 or was.normalized().dot(Vector2(wish.x, wish.z).normalized()) > 0.9)
	var now: Vector2 = was.move_toward(next, (player.start_push if gathers else player.most_push) * delta)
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
