extends TestCase
## What she does by herself at a press of E, and how the view shows it: down the slide, out of the pool, into it, in and
## out of the hot tub, up from a chair.

const POOL_SURFACE: float = -0.12

var place: Node3D
var p: Player
var her: Person

func before_each() -> void:
	InputRouter.clear_simulation()
	Settings.guided_view = true
	if place == null:
		place = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		get_tree().root.add_child.call_deferred(place)
		await frames(3)
		p = place.get_node(^"Player") as Player
		her = p.person
	p.reset_to_spawn()
	await frames(5)

func _put(at: Vector3, yaw: float) -> void:
	p.teleport(at, yaw)
	await frames(90)

## Watches until something is so. Gives the most the view and her hips moved in a frame, the most it turned, the share of
## frames her chest was well inside the picture, the lowest the view was, and how far she fell short of what she held.
func _watch(done: Callable, most: int, each: Callable = Callable()) -> Dictionary:
	var r: Dictionary = {"view": 0.0, "turn": 0.0, "hips": 0.0, "seen": 0.0, "low": INF, "hand": 0.0, "foot": 0.0, "frames": 0, "done": false}
	var was: Transform3D = p.camera.global_transform
	var hips: Vector3 = her.frame() * her.body.at(&"pelvis")
	var size: Vector2 = p.camera.get_viewport().get_visible_rect().size
	for i: int in most:
		await get_tree().process_frame
		var now: Transform3D = p.camera.global_transform
		var at: Vector3 = her.frame() * her.body.at(&"pelvis")
		r["view"] = maxf(r["view"], was.origin.distance_to(now.origin))
		r["turn"] = maxf(r["turn"], was.basis.z.angle_to(now.basis.z))
		r["hips"] = maxf(r["hips"], hips.distance_to(at))
		r["low"] = minf(r["low"], now.origin.y)
		if her.act_time() >= 0.0:
			r["hand"] = maxf(r["hand"], her.acts.short.x)
			r["foot"] = maxf(r["foot"], her.acts.short.y)
		var spot: Vector2 = p.camera.unproject_position(her.chest()) / size
		if not p.camera.is_position_behind(her.chest()) and spot.x > 0.12 and spot.x < 0.88 and spot.y > 0.08 and spot.y < 0.95:
			r["seen"] = float(r["seen"]) + 1.0
		r["frames"] = i + 1
		was = now
		hips = at
		if each.is_valid():
			each.call()
		if done.call():
			r["done"] = true
			break
	r["seen"] = float(r["seen"]) / float(r["frames"])
	return r

## How far the view is round to the front of her: 1 straight ahead of her, -1 behind her.
func _front() -> float:
	var to: Vector3 = (p.camera.global_position - her.chest()) * Vector3(1.0, 0.0, 1.0)
	return to.normalized().dot((her.frame().basis.z * Vector3(1.0, 0.0, 1.0)).normalized())

func _smooth(what: String, r: Dictionary, view: float = 0.2) -> void:
	check(r["done"], "%s: it never came to an end" % what)
	check(float(r["view"]) < view, "%s: the view jumped %.2f m in a frame" % [what, r["view"]])
	check(float(r["turn"]) < 0.07, "%s: the view turned %.1f degrees in a frame" % [what, rad_to_deg(r["turn"])])
	check(float(r["seen"]) > 0.97, "%s: she was in the picture for only %.0f%% of it" % [what, float(r["seen"]) * 100.0])

func test_slide_is_seen_from_the_front() -> void:
	await _put(Vector3(10.2, 3.05, -4.7), -PI * 0.5)
	InputRouter.press_interact()
	check(await until(func() -> bool: return p.state_name() == &"SlideRiding", 60), "she never made for the slide")
	var on: Dictionary = await _watch(func() -> bool: return her.act_time() < 0.0 and her.acting() == &"", 420)
	_smooth("getting on", on)
	check(int(on["frames"]) > 170, "she was on the slide after %d frames" % on["frames"])
	check(float(on["hips"]) < 0.045, "her hips jumped %.0f cm in a frame as she got on" % (float(on["hips"]) * 100.0))
	check(_front() > 0.5, "the view was not round in front of her when she set off: %.2f" % _front())
	var least: Array[float] = [1.0]
	var down: Dictionary = await _watch(func() -> bool: return p.state_name() != &"SlideRiding", 500, func() -> void: least[0] = minf(least[0], _front()))
	_smooth("going down", down)
	check(least[0] > 0.3, "the view was not in front of her all the way down: %.2f" % least[0])
	var after: Dictionary = await _watch(func() -> bool: return p.state_name() == &"SurfaceSwimming", 320)
	_smooth("falling in", after)
	check(float(after["low"]) > POOL_SURFACE + 0.1, "the view went under with her, to %.2f" % after["low"])
	await frames(200)
	check(p.camera.director.shot == null, "it still has the view in hand: %s" % (p.camera.director.shot.name if p.camera.director.shot != null else &""))

func test_climbs_out_over_the_edge() -> void:
	await _put(Vector3(16.3, -1.3, 2.6), -PI * 0.5)
	InputRouter.sim_move = Vector2(0, 1)
	await frames(45)
	InputRouter.sim_move = Vector2.ZERO
	check(await until(func() -> bool: return p.state_name() == &"SurfaceSwimming", 300), "she never came up")
	await frames(50)
	InputRouter.press_interact()
	await frames(2)
	check(her.acting() == &"climb", "she isn't climbing out but %s" % her.acting())
	var side: Array[float] = [1.0]
	var r: Dictionary = await _watch(func() -> bool: return her.acting() != &"climb", 420, func() -> void: side[0] = minf(side[0], absf(_front())))
	_smooth("climbing out", r)
	check(int(r["frames"]) > 170, "she was out in %d frames" % r["frames"])
	check(float(r["hips"]) < 0.05, "her hips jumped %.0f cm in a frame" % (float(r["hips"]) * 100.0))
	check(side[0] < 0.6, "it was never seen from the side: %.2f" % side[0])
	await frames(60)
	check(her.mode == Person.Mode.GROUND and absf(her.position_now().y - p.global_position.y) < 0.1, "she isn't standing on the deck")

func test_jumps_in_and_comes_up() -> void:
	await _put(Vector3(17.9, 0.05, 2.6), PI * 0.5)
	check(p.find_leap() != null, "she could not jump in here")
	InputRouter.press_interact()
	check(await until(func() -> bool: return her.acting() == &"leap", 200), "she never gathered herself")
	var r: Dictionary = await _watch(func() -> bool: return p.state_name() == &"SurfaceSwimming", 420)
	_smooth("jumping in", r)
	check(float(r["low"]) > POOL_SURFACE + 0.1, "the view went under with her, to %.2f" % r["low"])
	await _put(Vector3(0.0, 0.62, 1.0), 0.0)
	check(p.find_leap() == null, "she would jump into the pool from the sitting room")

func test_hot_tub_in_and_out() -> void:
	await _put(Vector3(3.0, 0.05, 2.2), -PI * 0.5)
	InputRouter.press_interact()
	check(await until(func() -> bool: return p.state_name() == &"Seated", 200), "she never made for the tub")
	var into: Dictionary = await _watch(func() -> bool: return her.is_sat(), 480)
	_smooth("into the tub", into)
	check(float(into["hips"]) < 0.05, "her hips jumped %.0f cm in a frame on the way in" % (float(into["hips"]) * 100.0))
	check(float(into["low"]) > 0.65, "the view was in the tub's water, at %.2f" % into["low"])
	InputRouter.press_interact()
	await frames(3)
	check(her.acting() == &"tub", "she gets up without climbing out")
	var out: Dictionary = await _watch(func() -> bool: return her.mode == Person.Mode.GROUND, 480)
	_smooth("out of the tub", out)
	check(float(out["hips"]) < 0.05, "her hips jumped %.0f cm in a frame on the way out" % (float(out["hips"]) * 100.0))

## The mouse always has the last word.
func test_you_can_look_for_yourself() -> void:
	await _put(Vector3(10.2, 3.05, -4.7), -PI * 0.5)
	InputRouter.press_interact()
	await until(func() -> bool: return p.state_name() == &"SlideRiding", 60)
	await frames(30)
	check(p.camera.director.leads(), "nothing was being shown")
	for i: int in 12:
		InputRouter.add_look(Vector2(0.05, 0.0))
		await get_tree().process_frame
	await frames(40)
	check(p.camera.director.taken, "it held on to the view")
	var yaw: float = p.rotation.y
	await frames(40)
	check(absf(wrapf(p.rotation.y - yaw, -PI, PI)) < 0.01, "it turned the view after you had taken it")

func test_guided_view_can_be_turned_off() -> void:
	Settings.guided_view = false
	await _put(Vector3(10.2, 3.05, -4.7), -PI * 0.5)
	InputRouter.press_interact()
	await until(func() -> bool: return p.state_name() == &"SlideRiding", 60)
	var yaw: float = p.rotation.y
	await frames(120)
	check(absf(wrapf(p.rotation.y - yaw, -PI, PI)) < 0.01, "it turned the view though it was told not to")
	Settings.guided_view = true

## Through her own eyes there is nothing to come round to, but the view goes with her head.
func test_through_her_eyes() -> void:
	Settings.camera_distance = 0.0
	await _put(Vector3(10.2, 3.05, -4.7), -PI * 0.5)
	InputRouter.press_interact()
	await until(func() -> bool: return p.state_name() == &"SlideRiding", 60)
	var on: Dictionary = await _eyes_go(func() -> bool: return p.state_name() != &"SlideRiding")
	check(on["done"] and float(on["most"]) < 0.13, "the slide: her eyes jumped %.2f m in a frame" % on["most"])
	await until(func() -> bool: return p.state_name() == &"SurfaceSwimming", 400)
	await _put(Vector3(16.9, -1.0, 2.6), -PI * 0.5)
	await until(func() -> bool: return p.state_name() == &"SurfaceSwimming", 300)
	await frames(60)
	InputRouter.press_interact()
	await frames(1)
	check(her.acting() == &"climb", "she isn't climbing out")
	var out: Dictionary = await _eyes_go(func() -> bool: return her.acting() == &"" and p.state_name() == &"Walking")
	check(out["done"] and float(out["most"]) < 0.13, "climbing out: her eyes jumped %.2f m in a frame" % out["most"])
	Settings.camera_distance = 1.0
	await frames(60)

func _eyes_go(done: Callable) -> Dictionary:
	var r: Dictionary = {"most": 0.0, "done": false}
	var was: Vector3 = p.camera.global_position
	for i: int in 700:
		await get_tree().process_frame
		r["most"] = maxf(r["most"], was.distance_to(p.camera.global_position))
		was = p.camera.global_position
		if done.call():
			r["done"] = true
			break
	return r

## A slow stretch, as while shaders compile, must not throw the view about.
func test_slow_pictures() -> void:
	await _put(Vector3(10.2, 3.05, -4.7), -PI * 0.5)
	InputRouter.press_interact()
	await frames(30)
	var cam: PlayerCamera = p.camera
	var far: float = 0.0
	for i: int in 40:
		cam._process(0.34)
		far = maxf(far, cam.global_position.distance_to(cam.pivot))
	check(cam.global_transform.is_finite() and far < 5.0, "with slow pictures the view went %.1f m from her" % far)
	p.camera.director.stop()

## While the view swings round behind her, the stick goes on meaning the way it meant when you pushed it.
func test_walks_straight_away_from_a_chair() -> void:
	var seat: Seat = place.get_node(^"Cottage/Seat6") as Seat
	var way: Vector3 = Basis(Vector3.UP, seat.facing_yaw()) * Vector3.FORWARD
	await _put(seat.eye_position() + way * 0.7 + Vector3.DOWN * 0.9, seat.facing_yaw())
	p.sit(seat)
	check(await until(func() -> bool: return her.is_sat(), 400), "she never sat down")
	await frames(120)
	# Seen from in front of her.
	p.rotation.y = seat.facing_yaw() + 2.6
	var from: Vector3 = her.position_now()
	InputRouter.sim_move = Vector2(0, 1)
	await until(func() -> bool: return p.state_name() == &"Walking", 120)
	await frames(150)
	InputRouter.sim_move = Vector2.ZERO
	var went: Vector3 = p.global_position - from
	check(went.dot(way) > 0.6, "she walked %.2f m away from the chair, and %.2f m to the side" % [went.dot(way), went.dot(way.cross(Vector3.UP))])

## Somewhere near a thing where she can stand and it isn't behind a wall, or null.
func _by(thing: Node3D) -> Variant:
	var at: Vector3 = thing.call(&"touch_point", p.global_position) if thing.has_method(&"touch_point") else thing.global_position
	for far: float in [0.8, 1.0, 1.25]:
		for i: int in 12:
			var spot: Vector3 = at + Basis(Vector3.UP, i * TAU / 12.0) * Vector3(0.0, 0.0, far)
			var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.2, spot + Vector3.DOWN * 2.2, 1, [p.get_rid()])
			var floor_: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(down)
			if floor_.is_empty():
				continue
			spot = floor_["position"]
			# On the floor, not on the furniture.
			if thing is Seat and absf(at.y - spot.y - 1.05) > 0.32 or thing is Lamp and at.y - spot.y < 0.5:
				continue
			var line: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.4, at, 1, [p.get_rid()])
			var wall: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(line)
			if p.can_stand_at(spot) and (wall.is_empty() or (wall["position"] as Vector3).distance_to(at) < 0.4):
				return spot
	return null

func _by_hand(which: Callable) -> void:
	var tried: int = 0
	for n: Node in place.find_children("*", "", true, false):
		if not n.has_method(&"touch_kind") or n is Door or not which.call(n):
			continue
		var thing: Node3D = n as Node3D
		var spot: Variant = _by(thing)
		if spot == null:
			continue
		var what: String = "%s/%s" % [thing.get_parent().name, thing.name]
		var to: Vector3 = thing.global_position - (spot as Vector3)
		await _put((spot as Vector3) + Vector3.UP * 0.03, atan2(-to.x, -to.z))
		# With her back to a wall the view begins too near to show much of her.
		if not p.free_to_use() or p.camera.global_position.distance_to(her.chest()) < 1.4:
			continue
		tried += 1
		p.aim_at(thing)
		InputRouter.press_interact()
		await get_tree().physics_frame
		check(p.camera.director.is_showing(&"use"), "%s: the view pays no attention" % what)
		var r: Dictionary = await _watch(func() -> bool: return p.camera.director.shot == null, 260)
		_smooth(what, r, 0.25)
	check(tried > 0, "nothing was tried")

func test_lamps_and_fires_by_hand() -> void:
	await _by_hand(func(n: Node) -> bool: return n is Lamp or n is Poker or n is TreeShake)

func test_plants_by_hand() -> void:
	await _by_hand(func(n: Node) -> bool: return n is PlantTouch)

func test_every_chair_shows_her() -> void:
	for n: Node in place.find_children("*", "Area3D", true, false):
		var seat: Seat = n as Seat
		if seat == null or her.seat_is_wet(seat.eye_position()):
			continue
		var what: String = "%s/%s" % [seat.get_parent().name, seat.name]
		var spot: Variant = _by(seat)
		if spot == null:
			continue
		var to: Vector3 = seat.eye_position() - (spot as Vector3)
		await _put((spot as Vector3) + Vector3.UP * 0.03, atan2(-to.x, -to.z))
		# With her back to a wall the view begins too near to show much of her.
		var room: bool = p.camera.global_position.distance_to(her.chest()) > 1.9
		p.sit(seat)
		var r: Dictionary = await _watch(func() -> bool: return her.is_sat() and p.camera.director.shot == null, 520)
		check(r["done"], "%s: it never let go of the view" % what)
		# It may have to come in past a post on the way.
		check((float(r["view"]) < 0.45 or not room) and float(r["turn"]) < 0.09, "%s: the view jumped %.2f m or %.1f degrees in a frame" % [what, r["view"], rad_to_deg(r["turn"])])
		check(float(r["seen"]) > (0.9 if room else 0.6), "%s: she was in the picture for only %.0f%% of it" % [what, float(r["seen"]) * 100.0])
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(her.eyes(), p.camera.global_position, 1, [p.get_rid()])
		check(p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "%s: something stands between the view and her" % what)
		p.change_state(&"Walking")
		await frames(10)
