extends TestCase
## The person herself: feet that stay where they are put, hands that arrive, seats that fit, and what she does alone.

var place: Node3D
var p: Player
var her: Person

func _go(path: String) -> void:
	if place != null and place.scene_file_path == path:
		return
	if place != null:
		place.queue_free()
		await frames(3)
	place = (load(path) as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(place)
	await frames(3)
	p = place.get_node(^"Player") as Player if place.has_node(^"Player") else (place as TestCourse).player
	her = p.person

func _course(at: Vector3, yaw: float = 0.0) -> void:
	await _go("res://tests/test_course.tscn")
	await _put(at, yaw)

func _house(at: Vector3, yaw: float = 0.0) -> void:
	await _go("res://scenes/main.tscn")
	await _put(at, yaw)

func _put(at: Vector3, yaw: float) -> void:
	InputRouter.clear_simulation()
	if p.state_name() == &"Seated":
		p.change_state(&"Walking")
	her.soak = 0.0
	p.teleport(at, yaw)
	await frames(30)

func before_each() -> void:
	InputRouter.clear_simulation()

## Where a point of hers is in the world.
func _out(point: Vector3) -> Vector3:
	return her.global_transform * point

func _sound(what: String) -> void:
	for i: int in her.body.pos.size():
		if not her.body.pos[i].is_finite() or not her.body.rot[i].is_finite() or her.body.pos[i].length() > 4.0:
			check(false, "%s: bone %d is at %s" % [what, i, her.body.pos[i]])
			return

func test_feet_stay_planted() -> void:
	for run: bool in [false, true]:
		await _course(Vector3(-2, 0.05, 14))
		InputRouter.sim_move = Vector2(0, 1)
		InputRouter.sim_run = run
		await frames(70)
		var was: Array[Vector3] = [Vector3.INF, Vector3.INF]
		var worst: float = 0.0
		var steps: Array[int] = [0]
		var count: Callable = func(_w: Vector3, _l: bool, _s: float) -> void: steps[0] += 1
		her.foot_down.connect(count)
		var from: Vector3 = p.global_position
		for i: int in 120:
			await get_tree().physics_frame
			for k: int in 2:
				var f: PersonGait.Foot = her.gait.feet[k]
				var ball: Vector3 = _out(her.body.ball_of(k))
				if f.planted and was[k].is_finite():
					worst = maxf(worst, Vector2(ball.x - was[k].x, ball.z - was[k].z).length())
				was[k] = ball if f.planted else Vector3.INF
		her.foot_down.disconnect(count)
		var stride: float = p.global_position.distance_to(from) / maxf(steps[0], 1.0)
		check(worst < 0.022, "%s: a planted foot slid %.1f cm in a frame" % ["running" if run else "walking", worst * 100.0])
		check(stride > (0.85 if run else 0.5) and stride < (1.5 if run else 0.95), "%s: steps of %.2f m" % ["running" if run else "walking", stride])

func test_feet_find_the_stairs() -> void:
	await _course(Vector3(-6, 0.05, -2.5))
	InputRouter.sim_move = Vector2(0, 1)
	var deepest: float = 0.0
	for i: int in 260:
		await get_tree().physics_frame
		if p.global_position.z < -7.4:
			break
		for k: int in 2:
			if her.gait.feet[k].planted:
				var ball: Vector3 = _out(her.body.ball_of(k))
				var floor_: Dictionary = her.ground_at(ball)
				if not floor_.is_empty():
					deepest = maxf(deepest, float(floor_["y"]) + her.body.ball_height - ball.y)
	check(p.global_position.z < -7.0, "climbed only to %s" % p.global_position)
	check(deepest < 0.07, "a foot sank %.0f cm into a stair" % (deepest * 100.0))

func test_does_something_when_left_alone() -> void:
	await _course(Vector3(-2, 0.05, 6))
	var seen: Dictionary = {}
	for i: int in 60 * 80:
		await get_tree().physics_frame
		var h: StringName = her.get(&"_habit")
		if h != &"":
			seen[h] = true
	check(seen.size() >= 3, "in 80 seconds she only did %s" % str(seen.keys()))
	_sound("idle")
	InputRouter.sim_move = Vector2(0, 1)
	await frames(50)
	check(her.get(&"_habit") == &"", "she walks off still doing %s" % her.get(&"_habit"))

func test_gets_wet_and_dries() -> void:
	await _course(Vector3(10, -1.2, 0))
	await frames(120)
	check(her.soak > 0.8, "after a swim she is %.2f wet" % her.soak)
	_sound("swimming")
	await _put(Vector3(-2, 0.05, 6), 0.0)
	her.soak = 0.9
	await frames(60 * 20)
	check(her.soak < 0.85 and her.soak > 0.4, "20 s later she is %.2f wet" % her.soak)

func test_slide_and_climb_out() -> void:
	await _course(Vector3(18, 0.05, 9))
	p.ride_slide((place as TestCourse).slide)
	for i: int in 300:
		await get_tree().physics_frame
		_sound("sliding")
		if p.state_name() != &"SlideRiding":
			break
	check(await until(func() -> bool: return her.mode == Person.Mode.SWIM, 200), "after the slide she is %s" % p.state_name())
	_sound("in the pool")

func test_hand_meets_the_door() -> void:
	await _house(Vector3(0.1, 0.05, 1.6))
	var door: Door = place.get_node(^"Cottage/FrontDoor") as Door
	if door.is_open:
		door.interact(p)
		await frames(70)
	var hold: Callable = door.grip(p.global_position)
	var to: Vector3 = (hold.call() as Vector3) - p.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	p.pitch = -0.2
	await frames(20)
	InputRouter.press_interact()
	var near: float = 9.0
	var moved_at: float = 9.0
	for i: int in 200:
		await get_tree().physics_frame
		var gap: float = 9.0
		for k: int in 2:
			gap = minf(gap, _out(her.body.palm_of(k)).distance_to(hold.call()))
		near = minf(near, gap)
		if door.is_open and moved_at > 8.0:
			moved_at = gap
	check(door.is_open, "the door is still shut")
	check(near < 0.07, "her hand came no nearer the handle than %.0f cm" % (near * 100.0))
	await frames(50)
	check(p.global_position.distance_to(hold.call()) > 0.3, "the door ran into her")
	check(moved_at < 0.12, "the door moved with her hand %.0f cm off" % (moved_at * 100.0))

func test_warms_her_hands() -> void:
	await _house(Vector3(0, 0.05, 1.0))
	var fire: Fireplace = place.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is Fireplace)[0]
	var heart: Vector3 = fire.to_global(fire.light_home)
	var way: Vector3 = -fire.global_basis.x
	var spot: Vector3 = Vector3.INF
	# Between the hearth and the coffee table, where anyone would stand.
	for out: float in [0.8, 0.9, 1.0, 1.3, 1.6]:
		for aside: float in [0.0, 0.3, -0.3, 0.6, -0.6]:
			var at: Vector3 = heart + way * out + way.cross(Vector3.UP) * aside
			if spot == Vector3.INF and p.can_stand_at(at + Vector3.UP * 0.02):
				spot = at + Vector3.UP * 0.02
	check(spot.is_finite(), "nowhere to stand at the fire")
	if not spot.is_finite():
		return
	await _put(spot, atan2(way.x, way.z))
	var most: float = 0.0
	var out: float = 0.0
	for i: int in 60 * 14:
		await get_tree().physics_frame
		most = maxf(most, float(her.get(&"_warm_hands")))
		if most > 0.95:
			for k: int in 2:
				var hand: Vector3 = _out(her.body.hand_of(k)) - her.position_now()
				out = maxf(out, -hand.dot(way))
	check(most > 0.95, "she never held out her hands (%.2f) at %s" % [most, p.global_position])
	check(out > 0.28, "her hands reach only %.0f cm toward the fire" % (out * 100.0))
	check(her.warmth > 0.8, "she is only %.2f warm" % her.warmth)

func test_sits_in_every_seat() -> void:
	await _house(Vector3(0, 0.05, 1.0))
	var seats: Array[Node] = place.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return n is Seat)
	for n: Node in seats:
		var seat: Seat = n as Seat
		var what: String = "%s/%s" % [seat.get_parent().name, seat.name]
		var way: Vector3 = Basis(Vector3.UP, seat.facing_yaw()) * Vector3.FORWARD
		p.reset_to_spawn()
		p.teleport(seat.eye_position() + way * 0.7 + Vector3.DOWN * 0.9, seat.facing_yaw())
		await frames(45)
		p.sit(seat)
		var near: float = INF
		var since: int = 0
		for i: int in 520:
			await get_tree().physics_frame
			since += 1 if her.is_sat() else 0
			# She starts in the middle of the hot tub here, and hard against the attic chimney: wait for the view.
			if since > 45 or (int(her.get(&"_sit")) > 0 and not (what.begins_with("Pool") or what == "Cottage/Seat9")):
				near = minf(near, her.distance_to_view(p.camera.global_position))
			if since > 100:
				break
		if since == 0:
			check(false, "%s: she never sat down" % what)
			continue
		_sound(what)
		var off: Vector3 = _out(her.body.at(&"pelvis")) - seat.eye_position()
		var ahead: float = off.dot(way)
		var aside: float = off.dot(way.cross(Vector3.UP))
		check(ahead > -0.42 and ahead < 0.22 and absf(aside) < 0.12, "%s: her hips are %.0f cm ahead of the seat and %.0f to the side" % [what, ahead * 100.0, aside * 100.0])
		check(off.y > -0.95 and off.y < -0.30, "%s: her hips are %.0f cm below her eyes" % [what, -off.y * 100.0])
		var shape: Dictionary = her.seats.find(seat.eye_position())
		check(not shape.is_empty(), "%s: not measured, run tools/bake_seats.tscn" % what)
		for k: int in 2:
			var thigh: float = her.body.at(&"thigh_l" if k == 0 else &"thigh_r").distance_to(her.body.knee_of(k))
			check(thigh > 0.3 and thigh < 0.55, "%s: a thigh is %.2f m long" % [what, thigh])
		check(near > 0.8, "%s: the view came within %.2f m of her, so she wasn't drawn" % [what, near])
		InputRouter.press_interact()
		if not await until(func() -> bool: return p.state_name() != &"Seated" and her.mode != Person.Mode.SEAT and her.mode != Person.Mode.CLIMB, 420):
			check(false, "%s: she never got up" % what)
			p.change_state(&"Walking")

func test_view_keeps_out_of_walls() -> void:
	await _house(Vector3(0, 0.05, 1.0))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4
	var bad: int = 0
	var first: String = ""
	InputRouter.sim_move = Vector2(0, 1)
	for i: int in 900:
		p.rotation.y += 0.045 * sin(i * 0.021) + (rng.randf_range(-1.2, 1.2) if i % 90 == 0 else 0.0)
		await get_tree().physics_frame
		var view: PlayerCamera = p.camera
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(view.pivot, view.global_position, 1, [p.get_rid()])
		if not p.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			bad += 1
			if first == "":
				first = "%s from %s" % [view.global_position.snappedf(0.01), view.pivot.snappedf(0.01)]
	check(bad < 9, "the view was behind something in %d of 900 frames, first at %s" % [bad, first])
