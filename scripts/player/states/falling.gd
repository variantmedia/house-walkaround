extends PlayerState

## She looks where she is going to come down this often, and can move this far over in the air to come down well.
const LOOKS: float = 0.10
const STEERS: float = 4.0
const STEERS_RATE: float = 6.0

var _fall_speed: float = 0.0
var _look: float = 0.0
## How she moves over to come down in the tub, or INF if she isn't going to.
var _over: Vector3 = Vector3.INF

func enter(_previous: StringName) -> void:
	_fall_speed = 0.0
	_look = 0.0
	_over = Vector3.INF

func physics_update(delta: float) -> void:
	_look_down(delta)
	if _over.is_finite():
		player.accelerate_horizontal(_over, STEERS_RATE, delta)
	else:
		player.accelerate_horizontal(player.wish_direction() * player.air_speed(), player.air_accel, delta)
	player.velocity.y = maxf(player.velocity.y - player.gravity * delta, -30.0)
	_fall_speed = maxf(_fall_speed, -player.velocity.y)
	var was_dry: bool = player.feet_water_depth() < 0.0
	var along: Vector3 = player.velocity * Vector3(1.0, 0.0, 1.0)
	player.move_and_slide()
	player.refresh_water()
	var depth: float = player.feet_water_depth()
	if was_dry and depth > 0.0 and _fall_speed > 1.5:
		player.splashed.emit(clampf(_fall_speed / 8.0, 0.2, 1.5))
	if player.is_on_floor() and player.land(_fall_speed, along):
		return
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

## From high up she sees where she is going to land. If that is the tub, or nearly, she makes sure of it.
func _look_down(delta: float) -> void:
	_look -= delta
	if _look > 0.0 or player.person == null:
		return
	_look = LOOKS
	var fall: Fall = Fall.ahead(player)
	_over = Vector3.INF
	if fall == null or not fall.is_hard():
		return
	player.show_fall(fall)
	var off: Vector3 = fall.off_the_tub(player)
	if off.is_finite():
		_over = (player.velocity * Vector3(1.0, 0.0, 1.0) + off / maxf(fall.time, 0.15)).limit_length(STEERS)
	player.person.fall_ends(fall)
