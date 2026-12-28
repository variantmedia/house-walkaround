extends TestCase
## A walk that is recorded and then done again goes the same way and does the same things.

var world: Node3D
var p: Player
var recorder: WalkRecorder

func before_each() -> void:
	InputRouter.clear_simulation()
	if world == null:
		world = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		get_tree().root.add_child.call_deferred(world)
		await frames(2)
		p = world.get_node(^"Player") as Player
		for n: Node in world.get_children():
			if n is WalkRecorder:
				recorder = n
	p.reset_to_spawn()
	await frames(20)

## Turns in steps, as the view does when the game runs slower than the physics.
func _go(to: Vector3, count: int = 400) -> void:
	for i: int in count:
		var way: Vector3 = to - p.global_position
		if Vector2(way.x, way.z).length() < 0.2:
			break
		if i % 3 == 0:
			InputRouter.add_look(Vector2(wrapf(p.rotation.y - atan2(-way.x, -way.z), -PI, PI) * 0.3, 0.01 * sin(i * 0.1)))
		InputRouter.sim_move = Vector2(0, 1)
		await get_tree().physics_frame
	InputRouter.sim_move = Vector2.ZERO
	await frames(10)

## Does the walk again and gives how far she strayed; sees gets a look at every step.
func _again(file: String, sees: Callable) -> WalkFilm:
	var film: WalkFilm = WalkFilm.new(FileAccess.open(file, FileAccess.READ).get_var())
	world.add_child(film)
	var done: Array[bool] = [false]
	film.finished.connect(func() -> void: done[0] = true)
	await film.begin(0.3)
	while not done[0]:
		await get_tree().physics_frame
		sees.call()
	return film

func test_a_walk_is_done_again() -> void:
	var door: Door = world.get_node(^"Cottage/FrontDoor") as Door
	door.put(false)
	p.teleport(Vector3(0.9, 0.05, 5.4), 0.6)
	await frames(30)
	check(recorder.start(), "it would not start")
	await _go(Vector3(0, 0, 0.75))
	for i: int in 20:
		InputRouter.add_look(Vector2(wrapf(p.rotation.y, -PI, PI) * 0.3, 0.0))
		await frames(1)
	InputRouter.press_interact()
	check(await until(func() -> bool: return door.is_open, 120), "the door never opened")
	await frames(40)
	await _go(Vector3(0.1, 0, -1.7))
	InputRouter.sim_jump = true
	await frames(4)
	InputRouter.sim_jump = false
	await frames(70)
	var seat: Seat = null
	for n: Node in world.find_children("*", "Area3D", true, false):
		if n is Seat and (seat == null or (n as Seat).global_position.distance_to(p.global_position) < seat.global_position.distance_to(p.global_position)):
			seat = n
	p.aim_at(seat)
	InputRouter.press_interact()
	await frames(150)
	check(p.state_name() == &"Seated", "she didn't sit down")
	InputRouter.sim_move = Vector2(0, 1)
	await until(func() -> bool: return p.state_name() != &"Seated", 200)
	InputRouter.sim_move = Vector2.ZERO
	await frames(30)
	var there: Vector3 = p.global_position
	var file: String = recorder.stop()
	check(file != "", "it was not saved")
	check(WalkFilm.last() == file, "the last walk is %s" % WalkFilm.last())
	var seen: Dictionary = {}
	var film: WalkFilm = await _again(file, func() -> void:
		seen[p.state_name()] = true
		if door.is_open:
			seen["door"] = true
		elif not seen.has("door"):
			seen["shut"] = true
	)
	check(film.worst < 0.05, "she strayed %.3f m, at step %d" % [film.worst, film.worst_at])
	check(p.global_position.distance_to(there) < 0.05, "she ended %.2f m away" % p.global_position.distance_to(there))
	for what: Variant in ["shut", "door", &"Falling", &"Seated"]:
		check(seen.has(what), "this time there was no %s" % what)
	film.queue_free()
	DirAccess.remove_absolute(file)

func test_the_view_is_evened_out() -> void:
	p.teleport(Vector3(0.9, 0.05, 5.4), 0.0)
	await frames(20)
	recorder.start()
	# A quick look round at 15 pictures a second, through the direction where the angle starts again
	for i: int in 160:
		if i % 4 == 0 and i > 40 and i < 120:
			InputRouter.add_look(Vector2(0.24, 0.0))
		await frames(1)
	var turned: float = p.rotation.y
	var file: String = recorder.stop()
	var turns: Array[float] = []
	var last: Array[float] = [NAN]
	var film: WalkFilm = await _again(file, func() -> void:
		if not is_nan(last[0]):
			turns.append(absf(wrapf(p.rotation.y - last[0], -PI, PI)))
		last[0] = p.rotation.y)
	check(turns.max() < 0.08, "the view turned %.3f in one step" % turns.max())
	check(absf(wrapf(p.rotation.y - turned, -PI, PI)) < 0.01, "it ended %.3f off" % wrapf(p.rotation.y - turned, -PI, PI))
	film.queue_free()
	DirAccess.remove_absolute(file)
