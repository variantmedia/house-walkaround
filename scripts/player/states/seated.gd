extends PlayerState

var seat: Seat
var _return_position: Vector3 = Vector3.ZERO
var _time: float = 0.0
var _base_yaw: float = 0.0
var _yaw_offset: float = 0.0

func begin(target: Seat) -> void:
	seat = target
	_return_position = player.global_position

func enter(_previous: StringName) -> void:
	_time = 0.0
	player.velocity = Vector3.ZERO
	player.set_solid(false)
	player.head_height_target = 0.0
	player.hide_height_change(seat.eye_position())
	player.global_position = seat.eye_position()
	_base_yaw = seat.facing_yaw()
	_yaw_offset = wrapf(player.rotation.y - _base_yaw, -PI, PI)

func exit(_next: StringName) -> void:
	player.head_height_target = Player.EYE_HEIGHT
	var spot: Vector3 = seat.exit_position(_return_position)
	player.hide_height_change(spot + Vector3.UP * Player.EYE_HEIGHT)
	player.global_position = spot
	player.set_solid(true)
	player.reset_physics_interpolation()

func apply_look(look: Vector2) -> void:
	_yaw_offset = clampf(_yaw_offset - look.x, -seat.look_limit, seat.look_limit)
	player.pitch = clampf(player.pitch - look.y, -1.2, 1.3)

func physics_update(delta: float) -> void:
	_time += delta
	if absf(_yaw_offset) > 0.9 and _time < 0.8 and seat.look_limit < 3.0:
		_yaw_offset = lerpf(_yaw_offset, 0.0, 1.0 - exp(-6.0 * delta))
	player.rotation.y = _base_yaw + _yaw_offset
	if _time > 0.4 and (InputRouter.move_vector().length() > 0.5 or InputRouter.jump_just_pressed()):
		stand()

func stand() -> void:
	player.change_state(&"Walking")
