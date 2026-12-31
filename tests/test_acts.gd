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

# --- Falls -----------------------------------------------------------------

## Runs from somewhere up high and jumps. on: how long the stick is held after that.
func _off(at: Vector3, yaw: float, runs: int, held: int) -> void:
	InputRouter.simulated = true
	await _put(at, yaw)
	InputRouter.sim_move = Vector2(0.0, 1.0)
	InputRouter.sim_run = true
	await frames(runs)
	InputRouter.sim_jump = true
	await frames(5)
	InputRouter.sim_jump = false
	for i: int in held:
		await get_tree().physics_frame

func test_off_the_roof_into_the_tub() -> void:
	# From the shingles above it, once straight at it and once well off to one side.
	for from: Array in [[Vector3(4.1, 5.6, -1.4), 200.0], [Vector3(3.6, 5.6, -1.4), 180.0]]:
		await _off(from[0], deg_to_rad(from[1]), 8, 0)
		var went_under: Array[bool] = [false]
		var lowest: Array[float] = [INF]
		var r: Dictionary = await _watch(func() -> bool: return p.state_name() == &"SurfaceSwimming", 400, func() -> void:
			if her.acting() == &"dunk":
				went_under[0] = went_under[0] or her.eyes().y < p.water.surface_y - 0.1
				lowest[0] = minf(lowest[0], (her.frame() * her.body.at(&"pelvis")).y))
		InputRouter.sim_move = Vector2.ZERO
		check(went_under[0], "her head never went under")
		check(lowest[0] > -0.9, "she went through the bottom")
		_smooth("into the tub", r, 0.32)
		await frames(120)
		check(p.state_name() == &"SurfaceSwimming", "she is %s, not in the water" % p.state_name())
		check(p.camera.director.shot == null or not p.camera.director.is_showing(&"fall"), "the view never let go")

func test_off_the_rail_onto_the_ground() -> void:
	InputRouter.simulated = true
	await _put(Vector3(7.0, 0.05, -0.5), PI)
	p.global_position = Vector3(7.0, 6.2, -0.9)
	p.velocity = Vector3(0.0, 1.0, 0.4)
	p.change_state(&"Falling")
	var wild: Array[bool] = [false]
	var low: Array[float] = [INF]
	check(await until(func() -> bool: wild[0] = wild[0] or her._wild; return p.state_name() == &"Landing", 120), "she took six metres in her stride")
	check(wild[0], "she fell as if it were a step")
	check(her.acting() == &"landing", "she did %s" % her.acting())
	var r: Dictionary = await _watch(func() -> bool: return p.state_name() == &"Walking", 200, func() -> void: low[0] = minf(low[0], (her.frame() * her.body.at(&"pelvis")).y))
	_smooth("landing", r, 0.32)
	check(low[0] < 0.42 and low[0] > 0.25, "her hips came down to %.2f" % low[0])
	check(float(r["foot"]) < 0.06, "a foot was %.0f cm off" % (100.0 * float(r["foot"])))

func test_rolls_when_she_comes_in_fast() -> void:
	# Beside the house, where there is room.
	InputRouter.simulated = true
	await _put(Vector3(13.2, 0.1, -9.5), PI)
	var from: Vector3 = p.global_position
	InputRouter.sim_move = Vector2(0.0, 1.0)
	InputRouter.sim_run = true
	p.global_position = from + Vector3.UP * 3.2
	p.velocity = Basis(Vector3.UP, p.rotation.y) * Vector3.FORWARD * 3.6
	p._air_speed = 3.6
	p.change_state(&"Falling")
	check(await until(func() -> bool: return p.state_name() == &"Landing", 120), "she never landed")
	check(her.acting() == &"roll", "she did not roll")
	var least: Array[float] = [INF]
	check(await until(func() -> bool:
		least[0] = minf(least[0], (her.frame() * her.body.at(&"head")).y - p.global_position.y)
		return p.is_grounded_state(), 120), "she never got up")
	InputRouter.sim_move = Vector2.ZERO
	InputRouter.sim_run = false
	check(least[0] > -0.02, "her head went %.0f cm into the ground" % (-100.0 * least[0]))
	check(p.velocity.length() > 1.0, "she stopped dead at the end of it")

func test_a_small_drop_is_only_a_step() -> void:
	InputRouter.simulated = true
	await _put(Vector3(7.0, 0.05, -0.5), PI)
	p.global_position.y = 1.3
	p.change_state(&"Falling")
	check(await until(func() -> bool: return p.is_grounded_state(), 90) and her.acting() == &"", "a metre was made much of")

# --- The ladder ------------------------------------------------------------

func _climb(at: Vector3, yaw: float) -> void:
	InputRouter.simulated = true
	await _put(at, yaw)
	check(p._target is LadderEnd, "nothing offers the ladder")
	InputRouter.press_interact()
	await get_tree().physics_frame
	check(p.state_name() == &"Climbing", "she is %s" % p.state_name())

func test_ladder_up() -> void:
	await _climb(Vector3(12.6, 0.05, -6.7), PI * 0.5)
	var rungs: Array[int] = [0]
	var count: Callable = func(surface: StringName, _running: bool) -> void: rungs[0] += 1 if surface == &"iron" else 0
	p.stepped.connect(count)
	var r: Dictionary = await _watch(func() -> bool: return p.state_name() != &"Climbing", 1000)
	p.stepped.disconnect(count)
	_smooth("up the ladder", r)
	check(p.global_position.distance_to(Vector3(10.9, 6.0, -6.92)) < 0.25, "she ended up at %s" % p.global_position)
	check(rungs[0] > 12, "only %d feet were heard on the rungs" % rungs[0])
	check(float(r["hand"]) < 0.04 and float(r["foot"]) < 0.04, "a hand was %.0f cm and a foot %.0f cm off a rung" % [100.0 * float(r["hand"]), 100.0 * float(r["foot"])])

func test_ladder_down() -> void:
	await _climb(Vector3(10.2, 6.05, -6.9), -PI * 0.5)
	var r: Dictionary = await _watch(func() -> bool: return p.state_name() != &"Climbing", 1000)
	_smooth("down the ladder", r)
	check(p.global_position.y < 0.1 and p.global_position.x > 11.7, "she ended up at %s" % p.global_position)
	check(float(r["hand"]) < 0.04 and float(r["foot"]) < 0.04, "a hand was %.0f cm and a foot %.0f cm off a rung" % [100.0 * float(r["hand"]), 100.0 * float(r["foot"])])

func test_ladder_change_of_mind() -> void:
	# Turns round half way, then lets go.
	await _climb(Vector3(12.6, 0.05, -6.7), PI * 0.5)
	check(await until(func() -> bool: return p.global_position.y > 2.6, 500), "she never got half way")
	InputRouter.press_interact()
	check(await until(func() -> bool: return p.global_position.y < 2.2, 200), "she would not turn round")
	InputRouter.press_interact()
	check(await until(func() -> bool: return p.global_position.y > 3.2, 300), "she would not turn round again")
	InputRouter.sim_jump = true
	check(await until(func() -> bool: return p.state_name() == &"Falling", 10), "she would not let go")
	InputRouter.sim_jump = false
	check(await until(func() -> bool: return p.is_grounded_state(), 260), "she never came down")
	check(p.global_position.y < 0.1 and p.global_position.x > 11.6, "she ended up at %s" % p.global_position)

func test_walking_out_at_the_top_takes_the_ladder() -> void:
	InputRouter.simulated = true
	await _put(Vector3(10.4, 6.05, -6.92), -PI * 0.5)
	InputRouter.sim_move = Vector2(0.0, 0.6)
	check(await until(func() -> bool: return p.state_name() == &"Climbing", 200), "she walked off the edge")
	InputRouter.sim_move = Vector2.ZERO
	check(await until(func() -> bool: return p.is_grounded_state(), 1000), "she never got down")

func test_falls_through_her_eyes() -> void:
	InputRouter.simulated = true
	await _put(Vector3(13.2, 0.1, -9.5), PI)
	Settings.camera_distance = 0.0
	await frames(40)
	var from: Vector3 = p.global_position
	for fast: float in [0.0, 3.6]:
		p.teleport(from, PI)
		InputRouter.sim_move = Vector2(0.0, 1.0) if fast > 0.0 else Vector2.ZERO
		InputRouter.sim_run = fast > 0.0
		p.global_position = from + Vector3.UP * 3.2
		p.velocity = Basis(Vector3.UP, p.rotation.y) * Vector3.FORWARD * fast
		p._air_speed = maxf(fast, 1.6)
		p.change_state(&"Falling")
		check(await until(func() -> bool: return p.state_name() == &"Landing", 120), "she never landed")
		check(her.acting() == &"landing", "she did %s with you looking out of her eyes" % her.acting())
		var r: Dictionary = await _eyes_go(func() -> bool: return p.is_grounded_state())
		# As fast as she was falling, and no faster.
		check(r["done"] and float(r["most"]) < 0.22, "landing: her eyes jumped %.2f m in a frame" % r["most"])
	InputRouter.sim_move = Vector2.ZERO
	Settings.camera_distance = 1.0
