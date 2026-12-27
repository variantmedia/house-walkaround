extends PlayerState

var seat: Seat
var _return_position: Vector3 = Vector3.ZERO
var _time: float = 0.0
## Asked to get up, but with something in her hand that has to go back first.
var _leaving: bool = false
var _base_yaw: float = 0.0
var _yaw_offset: float = 0.0
## Swings the view round to where she can be seen, until you look about yourself.
var _swing: float = 0.0
var _swing_to: float = 0.0

func begin(target: Seat) -> void:
	seat = target
	_return_position = player.global_position

func enter(_previous: StringName) -> void:
	_time = 0.0
	_leaving = false
	player.velocity = Vector3.ZERO
	player.set_solid(false)
	player.head_height_target = 0.0
	player.hide_height_change(seat.eye_position())
	player.global_position = seat.eye_position()
	_base_yaw = seat.facing_yaw()
	_yaw_offset = wrapf(player.rotation.y - _base_yaw, -PI, PI)
	_swing = 0.0
	if player.person != null:
		player.person.take_seat(seat)
		_swing_to = wrapf(player.camera.yaw_for_seat(seat.eye_position(), _base_yaw, player.rotation.y) - _base_yaw, -PI, PI)
		_swing = 2.4

func exit(_next: StringName) -> void:
	player.head_height_target = Player.EYE_HEIGHT
	var spot: Vector3 = seat.exit_position(_return_position)
	var stood: Variant = player.person.standing_place() if player.person != null else null
	if stood != null and player.can_stand_at(stood):
		spot = stood
	player.hide_height_change(spot + Vector3.UP * Player.EYE_HEIGHT)
	player.global_position = spot
	player.set_solid(true)
	player.reset_physics_interpolation()

func apply_look(look: Vector2) -> void:
	if look.length() > 0.004:
		_swing = 0.0
	_yaw_offset -= look.x
	if player.first_person():
		# Through her own eyes, no further round than her neck goes.
		var limit: float = maxf(seat.look_limit, absf(wrapf(_yaw_offset, -PI, PI)) - 0.08)
		_yaw_offset = clampf(wrapf(_yaw_offset, -PI, PI), -limit, limit)
	player.pitch = clampf(player.pitch - look.y, -1.2, 1.3)

func physics_update(delta: float) -> void:
	_time += delta
	if _swing > 0.0:
		_swing -= delta
		if not player.first_person():
			_yaw_offset += wrapf(_swing_to - _yaw_offset, -PI, PI) * (1.0 - exp(-2.6 * delta))
			player.pitch = lerpf(player.pitch, -0.16, 1.0 - exp(-2.0 * delta))
	elif player.person == null and absf(_yaw_offset) > 0.9 and _time < 0.8 and seat.look_limit < 3.0:
		_yaw_offset = lerpf(_yaw_offset, 0.0, 1.0 - exp(-6.0 * delta))
	player.rotation.y = _base_yaw + _yaw_offset
	if _leaving:
		if player.person.things.doing == PersonThings.Do.NOTHING:
			player.change_state(&"Walking")
	elif _time > 0.4 and (InputRouter.move_vector().length() > 0.5 or InputRouter.jump_just_pressed()):
		stand()

func stand() -> void:
	if player.person != null and player.person.things.doing != PersonThings.Do.NOTHING:
		player.person.things.put_down()
		_leaving = true
		return
	player.change_state(&"Walking")

## Picks up what is on the table beside her, puts it down again, or gets up if there is nothing there.
func use() -> void:
	var her: Person = player.person
	if her == null or _leaving:
		return
	if her.things.doing == PersonThings.Do.HOLD:
		her.things.put_down()
	elif her.things.doing == PersonThings.Do.NOTHING and her.thing_here() != null:
		her.pick_up()
	elif her.thing_here() == null:
		stand()

func prompt() -> String:
	var her: Person = player.person
	var there: Thing = her.thing_here() if her != null else null
	if there == null:
		return "Stand up"
	if _leaving or her.things.moving() or not her.is_sat():
		return ""
	return ("Put down the " if her.things.doing == PersonThings.Do.HOLD else "Pick up the ") + there.label()
