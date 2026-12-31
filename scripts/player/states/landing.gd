extends PlayerState
## Taking a high fall: on her feet, over her shoulder, or at the bottom of the hot tub. She does it by herself, and goes
## straight on out of it if she is wanted to.

var _wet: bool = false
var _up: bool = false

func enter(_previous: StringName) -> void:
	_wet = player.person.acting() == &"dunk"
	_up = false
	player.velocity = Vector3.ZERO
	player.set_solid(false)
	if _wet:
		player.submerged_changed.emit(true)

func exit(_next: StringName) -> void:
	player.set_solid(true)
	player.reset_physics_interpolation()
	if _wet and not _up:
		player.submerged_changed.emit(false)

func physics_update(_delta: float) -> void:
	var her: Person = player.person
	var act: PersonActs.Act = her.act_now()
	if act == null:
		_done()
		return
	player.global_position = her.position_now()
	var goes_on: bool = InputRouter.move_vector().length() > 0.4
	if goes_on and not _wet and act.time > act.length - PersonLandings.RUNS_ON:
		_done()
		her.run_on()
		return
	if _wet and not _up and act.time >= PersonLandings.SURFACES:
		_up = true
		player.submerged_changed.emit(false)
		player.refresh_water()
		player.surfaced.emit()

func _done() -> void:
	player.global_position = player.person.position_now() + Vector3.UP * 0.01
	player.refresh_water()
	if InputRouter.move_vector().length() > 0.4:
		player.velocity = Basis(Vector3.UP, player.person.facing) * Vector3.FORWARD * 1.5
	player.change_state(&"SurfaceSwimming" if player.feet_water_depth() > Player.SWIM_EXIT_DEPTH else &"Walking")
