extends PlayerState

var seat: Seat
var _return_position: Vector3 = Vector3.ZERO
var _time: float = 0.0
## Asked to get up, but with something in her hand that has to go back first.
var _leaving: bool = false
var _base_yaw: float = 0.0
var _yaw_offset: float = 0.0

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
	if player.person != null:
		player.person.take_seat(seat)
		# Round to where she can be seen, until you look about yourself.
		var shot: Director.Shot = Director.Shot.new(&"seat", player.camera.yaw_for_seat(seat.eye_position(), _base_yaw, player.rotation.y), -0.16)
		if player.person.acting() == &"tub":
			# From behind while she climbs over the rim, then across the water to her face as she lets herself down.
			var behind: float = shot.yaw
			var before: float = player.camera.clear_yaw(seat.eye_position() + Vector3.UP * 0.25, _base_yaw, [2.2, -2.2, 2.5, -2.5, 1.9, -1.9], 2.5, -0.26, player.rotation.y)
			shot.yaw = func() -> float: return before if player.person.acting() != &"tub" or player.person.act_time() > 1.7 else behind
			shot.pitch = -0.26
			shot.hold().from(2.5, 0.0).over_water().for_only(9.0)
		player.camera.director.show(shot.at_pace(2.3, 1.7))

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
	if player.person != null and not player.first_person():
		_look_out()

## Behind her again as she gets up, if you would otherwise be walking her straight back into the chair. The stick means
## "away from it" from the first moment, before the view has come round.
func _look_out() -> void:
	var off: float = wrapf(player.rotation.y - _base_yaw, -PI, PI)
	var director: Director = player.camera.director
	director.let_go()
	if player.person.seat_is_wet(seat.eye_position()):
		# She climbs out the way she came in: round to where she comes out, to meet her there.
		director.show(Director.Shot.new(&"rise", _base_yaw + 0.35 * signf(off), -0.20).hold().from(2.6, 0.0).at_pace(2.0, 1.4).over_water().for_only(4.6))
		return
	if absf(off) < 1.75 or not Settings.guided_view:
		return
	player.steer = -off
	director.show(Director.Shot.new(&"rise", _base_yaw + 0.25 * signf(off), -0.18).at_pace(2.3, 1.9))

func apply_look(look: Vector2) -> void:
	_yaw_offset -= look.x
	if player.first_person():
		# Through her own eyes, no further round than her neck goes.
		var limit: float = maxf(seat.look_limit, absf(wrapf(_yaw_offset, -PI, PI)) - 0.08)
		_yaw_offset = clampf(wrapf(_yaw_offset, -PI, PI), -limit, limit)
	else:
		player.rotate_y(-look.x)
	player.pitch = clampf(player.pitch - look.y, -1.2, 1.3)

func physics_update(delta: float) -> void:
	_time += delta
	if not player.first_person():
		_yaw_offset = wrapf(player.rotation.y - _base_yaw, -PI, PI)
	elif player.person == null and absf(_yaw_offset) > 0.9 and _time < 0.8 and seat.look_limit < 3.0:
		_yaw_offset = lerpf(_yaw_offset, 0.0, 1.0 - exp(-6.0 * delta))
	if player.first_person():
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
		_look_closer()
	elif her.things.doing == PersonThings.Do.NOTHING and her.thing_here() != null:
		her.pick_up()
		_look_closer()
	elif her.thing_here() == null:
		stand()

## In a little, to see what her hands are at.
func _look_closer() -> void:
	player.camera.director.show(Director.Shot.new(&"thing", NAN, -0.22).hold().from(1.65).at_pace(2.0).for_only(2.6))

func prompt() -> String:
	var her: Person = player.person
	var there: Thing = her.thing_here() if her != null else null
	if there == null:
		return "Stand up"
	if _leaving or her.things.moving() or not her.is_sat():
		return ""
	return ("Put down the " if her.things.doing == PersonThings.Do.HOLD else "Pick up the ") + there.label()
