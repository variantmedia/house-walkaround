extends TestCase
## Feet that slide are the surest sign of a puppet. How far each foot moves along the ground, in all, while it is down:
## setting off, stopping, turning about, going slowly, turning in a curve and on the stairs.

var place: Node3D
var p: Player
var her: Person

func _go(path: String, at: Vector3, yaw: float) -> void:
	InputRouter.clear_simulation()
	if place == null or place.scene_file_path != path:
		if place != null:
			place.queue_free()
			await frames(3)
		place = (load(path) as PackedScene).instantiate()
		get_tree().root.add_child.call_deferred(place)
		await frames(3)
		p = place.get_node(^"Player") as Player if place.has_node(^"Player") else (place as TestCourse).player
		her = p.person
	p.teleport(at, yaw)
	await frames(40)

## Plays it, and gives back the furthest a foot slid between coming down and lifting, the slide in all for each metre
## she went, and how many times a foot came down.
func _watch(count: int, each: Callable) -> Vector3:
	var was: Array[Vector3] = [Vector3.INF, Vector3.INF]
	var slid: Array[float] = [0.0, 0.0]
	var most: float = 0.0
	var all: float = 0.0
	var steps: int = 0
	var went: float = 0.0
	var at: Vector3 = p.global_position
	for i: int in count:
		each.call(i)
		await get_tree().physics_frame
		went += Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length()
		at = p.global_position
		for k: int in 2:
			var ball: Vector3 = her.global_transform * her.body.ball_of(k)
			var f: PersonGait.Foot = her.gait.feet[k]
			var down: bool = f.planted and f.step < 0.0 and f.again < 0.0
			if down and was[k].is_finite():
				var by: float = Vector2(ball.x - was[k].x, ball.z - was[k].z).length()
				slid[k] += by
				all += by
				most = maxf(most, slid[k])
			elif down:
				steps += 1
				slid[k] = 0.0
			was[k] = ball if down else Vector3.INF
	InputRouter.clear_simulation()
	return Vector3(most, all / maxf(went, 0.5), steps)

func _say(what: String, r: Vector3) -> void:
	print("    %s: %.1f cm at worst, %.1f cm a metre, %d steps" % [what, r.x * 100.0, r.y * 100.0, r.z])
	check(r.x < 0.02, "%s: a foot slid %.1f cm while it was down" % [what, r.x * 100.0])
	check(r.y < 0.015, "%s: her feet slide %.1f cm for every metre" % [what, r.y * 100.0])
	check(r.z >= 6, "%s: only %d steps" % [what, r.z])

func test_feet_do_not_slide() -> void:
	var course: String = "res://tests/test_course.tscn"
	for how: String in ["walking", "jogging", "running"]:
		var run: bool = how == "running"
		var push: float = 0.53 if how == "walking" else 1.0
		await _go(course, Vector3(-2, 0.05, 14), 0.0)
		_say(how + ", setting off and stopping", await _watch(260, func(i: int) -> void:
			InputRouter.sim_run = run
			InputRouter.sim_move = Vector2(0, push) if i % 130 < 70 else Vector2.ZERO))
		await _go(course, Vector3(-2, 0.05, 14), 0.0)
		_say(how + ", turning about", await _watch(300, func(i: int) -> void:
			InputRouter.sim_run = run
			@warning_ignore("integer_division")
			InputRouter.sim_move = Vector2(0, push) if (i / 60) % 2 == 0 else Vector2(0, -push)))
		await _go(course, Vector3(-2, 0.05, 14), 0.0)
		_say(how + ", square corners", await _watch(300, func(i: int) -> void:
			InputRouter.sim_run = run
			@warning_ignore("integer_division")
			InputRouter.sim_move = Vector2(0, push).rotated((i / 50) * PI * 0.5)))
		await _go(course, Vector3(-2, 0.05, 14), 0.0)
		_say(how + ", in a curve", await _watch(240, func(i: int) -> void:
			InputRouter.sim_run = run
			InputRouter.sim_move = Vector2(0, push).rotated(i * 0.02)))
	await _go(course, Vector3(-2, 0.05, 14), 0.0)
	_say("slowly", await _watch(300, func(_i: int) -> void: InputRouter.sim_move = Vector2(0, 0.19)))
	await _go("res://scenes/main.tscn", Vector3(-3.45, 0.65, -6.15), PI)
	_say("upstairs", await _watch(260, func(_i: int) -> void: InputRouter.sim_move = Vector2(0, 0.7)))
	await _go("res://scenes/main.tscn", Vector3(-3.45, 3.55, -1.9), 0.0)
	_say("downstairs", await _watch(260, func(_i: int) -> void: InputRouter.sim_move = Vector2(0, 0.7)))

## A thumb that slips off the stick, or crosses to the other key by mistake, for a few frames.
func test_a_slip_of_the_thumb() -> void:
	for slip: Vector2 in [Vector2.ZERO, Vector2(0, -1), Vector2(1, 0)]:
		await _go("res://tests/test_course.tscn", Vector3(-2, 0.05, 14), 0.0)
		InputRouter.sim_move = Vector2(0, 1)
		await frames(90)
		var facing: float = her.facing
		var pace: float = p.velocity.length()
		var turned: float = 0.0
		var slowest: float = pace
		for i: int in 40:
			InputRouter.sim_move = slip if i < 4 else Vector2(0, 1)
			await get_tree().physics_frame
			turned = maxf(turned, absf(wrapf(her.facing - facing, -PI, PI)))
			slowest = minf(slowest, p.velocity.length())
		InputRouter.clear_simulation()
		check(turned < 0.06 and slowest > pace * 0.93, "a slip to %s: she turned %.0f degrees, and slowed from %.2f to %.2f m/s" % [slip, rad_to_deg(turned), pace, slowest])
