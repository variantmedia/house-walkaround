extends PlayerState

var _time: float = 0.0

func enter(_previous: StringName) -> void:
	_time = 0.0
	player.set_swim_shape(true)
	player.submerged_changed.emit(true)

func exit(next: StringName) -> void:
	player.submerged_changed.emit(false)
	if next != &"SurfaceSwimming":
		player.set_swim_shape(false)

func physics_update(delta: float) -> void:
	_time += delta
	var input: Vector2 = InputRouter.move_vector()
	var basis: Basis = player.camera_basis()
	var wish: Vector3 = -basis.z * input.y + basis.x * input.x
	if InputRouter.jump_held():
		wish.y += 1.0
	if InputRouter.descend_held():
		wish.y -= 1.0
	wish = wish.limit_length(1.0) * player.dive_speed * (1.35 if InputRouter.run_held() else 1.0)
	# Quadratic-feeling drag: quick to settle, long glide at the end.
	var drag: float = 1.3 + player.velocity.length() * 0.45
	var v: Vector3 = player.velocity
	v += (wish * drag - v * drag) * delta
	if wish == Vector3.ZERO:
		v.y += 0.55 * delta
	player.velocity = v
	player.move_and_slide()
	player.refresh_water()
	if player.water == null:
		player.change_state(&"Falling")
	elif player.eye_water_depth() < -0.02 and _time > 0.15:
		player.velocity.y = minf(player.velocity.y, 0.9)
		player.surfaced.emit()
		player.change_state(&"SurfaceSwimming")
