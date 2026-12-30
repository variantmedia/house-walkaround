extends TestCase
## Walks the finished world: path, cottage, attic, annex levels, slide, pool and tub.

var world: Node3D
var p: Player

func before_each() -> void:
	InputRouter.clear_simulation()
	if world == null:
		world = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		get_tree().root.add_child.call_deferred(world)
		await frames(2)
		p = world.get_node(^"Player") as Player
	p.reset_to_spawn()
	await frames(25)

## Steers through the points like a player would; returns false when stuck.
func _walk(points: Array, run: bool = true, reach: float = 0.35) -> bool:
	for target: Vector3 in points:
		var best: float = 1.0e9
		var stalled: int = 0
		while true:
			var to: Vector3 = target - p.global_position
			var flat: float = Vector2(to.x, to.z).length()
			if flat < reach:
				break
			p.rotation.y = atan2(-to.x, -to.z)
			InputRouter.sim_move = Vector2(0, 1)
			InputRouter.sim_run = run and flat > 1.2
			await get_tree().physics_frame
			if flat < best - 0.02:
				best = flat
				stalled = 0
			else:
				stalled += 1
			if stalled > 90:
				InputRouter.clear_simulation()
				check(false, "stuck at %s on the way to %s (%s)" % [p.global_position.snappedf(0.01), target, p.state_name()])
				return false
	InputRouter.clear_simulation()
	await frames(8)
	return true

func _near(value: float, wanted: float, tolerance: float, what: String) -> void:
	check(absf(value - wanted) < tolerance, "%s is %.2f, wanted %.2f" % [what, value, wanted])

func _door(node: String, open: bool) -> void:
	var d: Door = world.get_node(node) as Door
	if d.is_open != open:
		d.interact(p)
		await frames(65)

func test_spawn_is_on_the_path() -> void:
	check(p.is_grounded_state(), "state is %s" % p.state_name())
	check(p.surface_below() == &"stone", "path surface is %s" % p.surface_below())

func test_path_to_front_door_and_inside() -> void:
	await _door("Cottage/FrontDoor", false)
	if not await _walk([Vector3(5.2, 0, 28), Vector3(4.4, 0, 23), Vector3(3.2, 0, 18), Vector3(2.8, 0, 13), Vector3(2.0, 0, 9), Vector3(0.4, 0, 5), Vector3(0, 0, 2.6), Vector3(0, 0, 0.75)]):
		return
	_near(p.global_position.y, 0.6, 0.08, "porch height")
	InputRouter.sim_move = Vector2(0, 1)
	p.rotation.y = 0.0
	await frames(60)
	check(p.global_position.z > 0.0, "walked through the closed door to z %.2f" % p.global_position.z)
	InputRouter.clear_simulation()
	p.pitch = -0.1
	await frames(4)
	await _walk([Vector3(0, 0, 0.75)])
	p.rotation.y = 0.0
	await frames(10)
	InputRouter.press_interact()
	# She steps up to it first, and that takes a little longer from a little further off.
	check(await until(func() -> bool: return (world.get_node("Cottage/FrontDoor") as Door).is_open, 90), "E did not open the front door")
	await frames(40)
	await _walk([Vector3(0.1, 0, -1.7)])
	_near(p.global_position.y, 0.6, 0.05, "living room floor")
	check(p.surface_below() == &"wood", "floor sounds like %s" % p.surface_below())

## Pressing E and walking on at once is how anyone does it. The door opens, and she goes in upright.
func test_walks_in_as_the_door_opens() -> void:
	await _door("Cottage/FrontDoor", false)
	p.teleport(Vector3(0, 0.65, 0.75), 0.0)
	p.pitch = -0.1
	await frames(30)
	InputRouter.press_interact()
	await frames(2)
	InputRouter.sim_move = Vector2(0, 1)
	var bent: float = 0.0
	for i: int in 260:
		await get_tree().process_frame
		bent = maxf(bent, (p.person.body.way(&"spine3") * Vector3.UP).angle_to(Vector3.UP))
		if p.global_position.z < -1.2:
			break
	InputRouter.clear_simulation()
	check(p.global_position.z < -1.2, "she only got to z %.2f" % p.global_position.z)
	check(rad_to_deg(bent) < 22.0, "she bent over by %.0f degrees" % rad_to_deg(bent))

## No wall, plant or chair where the stairs come out.
func test_stairs_come_out_in_the_clear() -> void:
	for f: Dictionary in Contacts.of_house().flights:
		var edges: PackedVector3Array = f["edges"]
		var on: Vector3 = ((edges[-1] - edges[0]) * Vector3(1, 0, 1)).normalized()
		# The library's side door shuts right behind its steps.
		if get_tree().get_nodes_in_group(&"doors").any(func(n: Node) -> bool: return (n as Node3D).global_position.distance_to(edges[-1]) < 0.9):
			continue
		for d: float in [0.35, 0.60]:
			check(p.can_stand_at(edges[-1] + on * d + Vector3.UP * 0.01, 0.20), "something stands %.2f m past the top of the stairs at %s" % [d, edges[-1].snappedf(0.01)])
	# Up from the library, she turns through a doorway into the game room.
	for z: float in [-9.0, -8.6, -8.2]:
		check(p.can_stand_at(Vector3(10.1, 3.01, z), 0.20), "something stands in the doorway at the top of the stairs, at z %.1f" % z)

## Every handrail can be seen, and got hold of, from one side at least.
func test_handrails_clear_the_walls() -> void:
	var probe: MeshProbe = MeshProbe.new(world)
	world.add_child(probe)
	for r: Dictionary in Contacts.of_house().rails:
		var points: PackedVector3Array = r["points"]
		var hidden: int = 0
		var seen: int = 0
		for i: int in range(0, points.size() - 1, 4):
			var at: Vector3 = points[i].lerp(points[i + 1], 0.5)
			var side: Vector3 = (points[i + 1] - points[i]).cross(Vector3.UP).normalized() * 0.25
			probe.feel(AABB(at - Vector3.ONE * 0.3, Vector3.ONE * 0.6))
			await frames(2)
			var free: bool = false
			for way: Vector3 in [side, -side]:
				var hit: Dictionary = probe.ray(at + way, at)
				free = free or hit.is_empty() or (hit["position"] as Vector3).distance_to(at) < 0.05
			seen += 1
			hidden += 0 if free else 1
		check(hidden * 5 <= seen, "the rail from %s is in a wall at %d of %d places" % [points[0].snappedf(0.01), hidden, seen])
	probe.queue_free()

func test_living_room_kitchen_dining_loop() -> void:
	p.teleport(Vector3(0.1, 0.65, -1.7), 0.0)
	await _walk([Vector3(1.0, 0, -1.9), Vector3(2.75, 0, -1.7), Vector3(1.0, 0, -1.9), Vector3(0.45, 0, -2.6), Vector3(0.6, 0, -3.2), Vector3(1.75, 0, -3.35), Vector3(1.8, 0, -5.2), Vector3(0.6, 0, -5.55), Vector3(-1.5, 0, -5.55), Vector3(-1.6, 0, -3.4), Vector3(-0.9, 0, -2.0)], false)

func test_attic_by_the_stairs() -> void:
	p.teleport(Vector3(-1.5, 0.65, -5.6), 0.0)
	if not await _walk([Vector3(-2.4, 0, -5.85), Vector3(-3.45, 0, -5.85), Vector3(-3.45, 0, -2.2)], false):
		return
	_near(p.global_position.y, 3.5, 0.08, "attic floor")
	await _walk([Vector3(-2.4, 0, -2.0), Vector3(-2.3, 0, -2.8), Vector3(-0.85, 0, -2.75), Vector3(-0.85, 0, -0.9)], false)
	_near(p.global_position.y, 3.84, 0.08, "attic by the window")
	await _walk([Vector3(-0.85, 0, -2.75), Vector3(-2.3, 0, -2.8), Vector3(-2.4, 0, -2.0), Vector3(-3.45, 0, -2.0)], false)
	# Right off the last step: she no longer coasts there, now that she takes stairs at a stair's pace.
	await _walk([Vector3(-3.4, 0, -6.2)], false, 0.12)
	_near(p.global_position.y, 0.6, 0.08, "back downstairs")

## Walks the whole flight up and down at three distances from the wall, and expects an even climb.
func test_full_stairs_are_smooth() -> void:
	for x: float in [-3.6, -3.45, -3.3]:
		p.teleport(Vector3(x, 0.65, -6.15), PI)
		await frames(15)
		for up: bool in [true, false]:
			p.rotation.y = PI if up else 0.0
			var goal: float = -1.9 if up else -6.1
			var last: float = p.global_position.y
			var worst: float = 0.0
			var n: int = 0
			while absf(p.global_position.z - goal) > 0.15 and n < 420:
				InputRouter.sim_move = Vector2(0, 1)
				await get_tree().physics_frame
				worst = maxf(worst, (last - p.global_position.y) if up else (p.global_position.y - last))
				check(absf(p.global_position.y - last) < 0.12, "jolt of %.2f m at %s" % [p.global_position.y - last, p.global_position.snappedf(0.01)])
				last = p.global_position.y
				n += 1
			InputRouter.clear_simulation()
			await frames(10)
			check(n < 420, "stuck at %s going %s" % [p.global_position.snappedf(0.01), "up" if up else "down"])
			check(worst < 0.02, "slipped %.3f m the wrong way going %s" % [worst, "up" if up else "down"])
			_near(p.global_position.y, 3.5 if up else 0.6, 0.06, "end of the flight")

## Nothing gets through the banister, the guard rail, the newels or the panelling.
func test_banister_and_guard_rail_hold() -> void:
	var tries: Array[Array] = [[Vector3(-3.4, 1.9, -4.7), Vector3(1, 0, 0), "the flight rail, low"], [Vector3(-3.4, 2.85, -3.8), Vector3(1, 0, 0), "the flight rail, high"], [Vector3(-2.4, 3.55, -4.6), Vector3(-1, 0, 0), "the attic guard rail"], [Vector3(-2.4, 3.55, -3.0), Vector3(-1, 0, 0), "the guard by the landing newel"], [Vector3(-3.45, 3.55, -5.75), Vector3(0, 0, 1), "the guard at the back"], [Vector3(-2.5, 0.65, -4.95), Vector3(-1, 0, 0), "the panelling"], [Vector3(-3.45, 0.65, -1.9), Vector3(0, 0, -1), "the cupboard door"]]
	for t: Array in tries:
		var from: Vector3 = t[0]
		var push: Vector3 = t[1]
		p.teleport(from, atan2(-push.x, -push.z))
		await frames(6)
		var y: float = p.global_position.y
		InputRouter.sim_move = Vector2(0, 1)
		InputRouter.sim_run = true
		await frames(70)
		InputRouter.clear_simulation()
		await frames(6)
		check((p.global_position - from).dot(push) < 0.75, "got through %s to %s" % [t[2], p.global_position.snappedf(0.01)])
		check(absf(p.global_position.y - y) < 0.6, "fell at %s to %s" % [t[2], p.global_position.snappedf(0.01)])

## At the end she goes round the foot of the slide, not through it.
func test_garden_loop_round_the_house() -> void:
	p.teleport(Vector3(0.2, 0.1, 5.4), 0.0)
	await frames(10)
	if not await _walk([Vector3(0.2, 0, 4.4), Vector3(-3.2, 0, 5.2), Vector3(-6.0, 0, 4.6), Vector3(-7.9, 0, 3.2), Vector3(-8.15, 0, 0.5), Vector3(-8.15, 0, -4.8), Vector3(-7.3, 0, -7.0), Vector3(-4.6, 0, -8.9), Vector3(0, 0, -9.3), Vector3(3.2, 0, -10.6), Vector3(6.2, 0, -11.5), Vector3(10.8, 0, -11.5), Vector3(13.7, 0, -10.6), Vector3(14.9, 0, -8.6), Vector3(13.0, 0, -6.2), Vector3(11.6, 0, -3.2), Vector3(11.25, 0, -2.2), Vector3(11.1, 0, -1.3)]):
		return
	check(p.surface_below() == &"stone", "terrace sounds like %s" % p.surface_below())

## Every step of the path behind the house has a lamp close by, and all of them fade out with distance.
func test_back_path_is_lit() -> void:
	var lamps: Array[Vector3] = []
	for node: Node in world.get_node(^"Garden").find_children("*", "Light3D", true, false):
		var l: Light3D = node as Light3D
		if l.global_position.z < -5.0:
			check(l.distance_fade_enabled, "%s never fades" % l.name)
			if l is OmniLight3D:
				lamps.append(l.global_position)
	for step: Vector3 in [Vector3(-7.9, 0, -5.8), Vector3(-7.0, 0, -7.4), Vector3(-5.4, 0, -8.5), Vector3(-3.0, 0, -9.1), Vector3(-0.5, 0, -9.2), Vector3(1.6, 0, -9.9), Vector3(3.4, 0, -10.7), Vector3(5.5, 0, -11.3), Vector3(7.5, 0, -11.6), Vector3(9.5, 0, -11.6), Vector3(11.5, 0, -11.4), Vector3(13.3, 0, -10.8), Vector3(14.6, 0, -9.2), Vector3(14.9, 0, -7.8)]:
		var best: float = 99.0
		for l: Vector3 in lamps:
			best = minf(best, Vector2(l.x - step.x, l.z - step.z).length())
		check(best < 2.6, "nearest lamp to %s is %.1f m away" % [step, best])

func test_fire_terrace() -> void:
	p.teleport(Vector3(12.4, 0.1, -7.6), 0.0)
	await frames(10)
	if not await _walk([Vector3(14.6, 0, -7.6), Vector3(16.6, 0, -6.2), Vector3(17.9, 0, -3.9), Vector3(18.1, 0, -1.6), Vector3(17.8, 0, 0.6), Vector3(18.5, 0, 1.6), Vector3(19.6, 0, 0.9), Vector3(20.9, 0, -0.1), Vector3(22.6, 0, 0.1), Vector3(24.0, 0, 1.0), Vector3(24.1, 0, 2.5), Vector3(23.4, 0, 4.0)]):
		return
	# The pit keeps people out of the flames, the seat wall keeps them off the slope.
	for heading: float in [atan2(p.global_position.x - 22.3, p.global_position.z - 2.5), -PI / 2.0]:
		p.rotation.y = heading
		InputRouter.sim_move = Vector2(0, 1)
		await frames(70)
		InputRouter.clear_simulation()
		await frames(5)
		var away: float = Vector2(p.global_position.x - 22.3, p.global_position.z - 2.5).length()
		check(away > 0.7 and away < 3.2, "ended %.2f m from the middle of the fire" % away)

func test_cottage_to_library() -> void:
	await _door("Cottage/SideDoor", true)
	p.teleport(Vector3(2.0, 0.65, -5.2), 0.0)
	if await _walk([Vector3(3.2, 0, -5.9), Vector3(4.6, 0, -5.9), Vector3(6.0, 0, -6.6)], false):
		_near(p.global_position.y, 0.0, 0.08, "library floor")

## The steps between them carry her up as well.
func test_library_to_cottage() -> void:
	await _door("Cottage/SideDoor", true)
	p.teleport(Vector3(6.4, 0.05, -5.9), PI / 2.0)
	await frames(10)
	if await _walk([Vector3(5.6, 0, -5.9), Vector3(4.9, 0, -5.9), Vector3(4.2, 0, -5.9), Vector3(3.2, 0, -5.9)], false):
		_near(p.global_position.y, 0.6, 0.05, "cottage floor")

## Under every tread in the house there is something solid to walk on, across its whole width.
func test_every_stair_is_solid() -> void:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	for f: Dictionary in Contacts.of_house().flights:
		var edges: PackedVector3Array = f["edges"]
		var on: Vector3 = ((edges[-1] - edges[0]) * Vector3(1, 0, 1)).normalized()
		var wide: Vector3 = on.cross(Vector3.UP) * (float(f["wide"]) * 0.5 - 0.2)
		for edge: Vector3 in edges:
			for side: float in [-1.0, 0.0, 1.0]:
				var at: Vector3 = edge + on * 0.02 + wide * side
				var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN * 0.8, 1, [p.get_rid()])
				var hit: Dictionary = space.intersect_ray(ray)
				var y: float = (hit["position"] as Vector3).y if not hit.is_empty() else -INF
				check(absf(y - at.y) < 0.13, "%.2f m between the tread at %s and what carries her" % [at.y - y, at.snappedf(0.01)])

func test_annex_levels_on_foot() -> void:
	p.teleport(Vector3(8.2, 0.05, -2.0), 0.0)
	if not await _walk([Vector3(5.8, 0, -3.4), Vector3(5.4, 0, -6.6), Vector3(4.85, 0, -8.3), Vector3(4.85, 0, -9.4), Vector3(9.9, 0, -9.4)]):
		return
	_near(p.global_position.y, 3.0, 0.08, "game room floor")
	if not await _walk([Vector3(10.1, 0, -8.3), Vector3(10.2, 0, -5.9), Vector3(9.9, 0, -3.2), Vector3(6.85, 0, -3.2), Vector3(6.85, 0, -5.6), Vector3(5.6, 0, -7.4), Vector3(4.85, 0, -8.3), Vector3(4.85, 0, -9.4), Vector3(9.9, 0, -9.4)]):
		return
	_near(p.global_position.y, 6.0, 0.08, "terrace floor")
	await _walk([Vector3(9.95, 0, -6.6), Vector3(5.5, 0, -6.5), Vector3(5.3, 0, -3.5), Vector3(10.2, 0, -3.3)])
	_near(p.global_position.y, 6.0, 0.08, "terrace")

func test_railings_hold() -> void:
	for start: Array in [[Vector3(8, 6.05, -3.2), PI], [Vector3(10.4, 6.05, -4), -PI / 2.0], [Vector3(8, 3.05, -3.0), PI], [Vector3(10.4, 3.05, -3.2), -PI / 2.0], [Vector3(8, 6.05, -8.4), 0.0]]:
		p.teleport(start[0], start[1])
		InputRouter.sim_move = Vector2(0, 1)
		InputRouter.sim_run = true
		await frames(90)
		InputRouter.clear_simulation()
		check(p.global_position.y > (start[0] as Vector3).y - 0.3, "fell from %s to %s" % [start[0], p.global_position.snappedf(0.01)])

func test_slide_into_pool() -> void:
	p.teleport(Vector3(9.9, 3.05, -4.6), -PI / 2.0)
	await frames(10)
	InputRouter.sim_move = Vector2(0, 1)
	check(await until(func() -> bool: return p.state_name() == &"SlideRiding", 150), "never entered the slide, at %s" % p.global_position.snappedf(0.01))
	InputRouter.clear_simulation()
	check(await until(func() -> bool: return p.state_name() != &"SlideRiding", 900), "ride never ended")
	check(await until(func() -> bool: return p.state_name() in [&"SurfaceSwimming", &"Underwater"], 200), "did not land in the pool: %s at %s" % [p.state_name(), p.global_position.snappedf(0.01)])
	check(await until(func() -> bool: return p.state_name() == &"SurfaceSwimming", 400), "did not float back up")

## Up the step, either on foot or with E, and into the tub without a jump on the way down.
func test_slide_start() -> void:
	for by_key: bool in [false, true]:
		p.teleport(Vector3(10.4 if by_key else 9.95, 3.05, -4.6), -PI / 2.0, -0.45)
		await frames(20)
		check(p.state_name() == &"Walking", "standing at the slide")
		if by_key:
			InputRouter.interact_pressed.emit()
		else:
			InputRouter.sim_move = Vector2(0, 1)
		var before: Vector3 = p.global_position
		var jump: float = 0.0
		var lowest: float = 9.0
		var ticks: int = 0
		while p.state_name() != &"SlideRiding" and ticks < 240:
			await get_tree().physics_frame
			ticks += 1
			jump = maxf(jump, p.global_position.distance_to(before))
			before = p.global_position
		InputRouter.clear_simulation()
		check(p.state_name() == &"SlideRiding", "the ride did not start (%s)" % ("E" if by_key else "on foot"))
		while p.state_name() == &"SlideRiding" and ticks < 1500:
			await get_tree().physics_frame
			ticks += 1
			jump = maxf(jump, p.global_position.distance_to(before))
			before = p.global_position
			if before.x < 12.0 and before.z < -4.0:
				lowest = minf(lowest, before.y)
		check(jump < 0.16, "a jump of %.2f m on the way" % jump)
		check(lowest > 2.95, "sank into the tub: %.2f" % lowest)
		var wet: bool = false
		for i: int in 120:
			await get_tree().physics_frame
			wet = wet or p.water != null
		check(wet, "did not end in the pool")

## The tub's floor, its water, the weir and the flume follow on from one another.
func test_slide_tub_meets_deck_and_flume() -> void:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	for x: float in [10.6, 10.9, 11.05, 11.2]:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 4.2, -4.6), Vector3(x, 2.0, -4.6), 1))
		check(not hit.is_empty() and absf((hit.get("position", Vector3.ZERO) as Vector3).y - 3.06) < 0.09, "no footing at x = %.2f" % x)
	var ride: Waterslide = world.get_node(^"Pool/Waterslide") as Waterslide
	check(ride.rider_position(0.0).y - 3.13 < 0.12 and ride.rider_position(0.0).y > 3.13, "the ride starts off the step")

func test_pool_dive_and_walk_out() -> void:
	p.teleport(Vector3(12.5, -1.4, 2.5), 0.0)
	check(await until(func() -> bool: return p.state_name() == &"SurfaceSwimming", 400), "no surface swim: %s" % p.state_name())
	InputRouter.sim_descend = true
	await frames(120)
	check(p.state_name() == &"Underwater", "dive state is %s" % p.state_name())
	check(p.global_position.y + Player.EYE_HEIGHT > -2.6, "sank through the pool floor, eyes at %.2f" % (p.global_position.y + Player.EYE_HEIGHT))
	InputRouter.clear_simulation()
	await until(func() -> bool: return p.state_name() == &"SurfaceSwimming", 500)
	p.rotation.y = PI * 0.75
	if await _walk([Vector3(9.4, 0, 4.2), Vector3(7.4, 0, 5.9), Vector3(6.4, 0, 8.6)], false):
		check(p.is_grounded_state() and p.global_position.y > -0.1, "not standing on the deck: %s %s" % [p.state_name(), p.global_position.snappedf(0.01)])

func test_pool_edge_climb() -> void:
	p.teleport(Vector3(16.6, -1.3, 2.6), -PI / 2.0)
	await until(func() -> bool: return p.state_name() == &"SurfaceSwimming", 300)
	InputRouter.sim_move = Vector2(0, 1)
	await frames(90)
	InputRouter.press_interact()
	await frames(60)
	InputRouter.clear_simulation()
	await frames(30)
	check(p.is_grounded_state(), "still %s at %s" % [p.state_name(), p.global_position.snappedf(0.01)])

func test_hot_tub() -> void:
	# Aim at the tub from the deck and press E, as a player would.
	var seat: Seat = null
	for n: Node in world.get_node("Pool").get_children():
		if n is Seat and seat == null:
			seat = n as Seat
	var target: Vector3 = (seat.get_node("Shape") as Node3D).global_position
	var stand: Vector3 = _standing_spot(seat)
	p.teleport(stand, 0.0)
	await frames(10)
	var to: Vector3 = target - (p.get_node("Head") as Node3D).global_position
	p.teleport(p.global_position, atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	await frames(4)
	InputRouter.press_interact()
	await frames(40)
	check(p.state_name() == &"Seated", "E did not enter the tub from %s (%s)" % [stand.snappedf(0.01), p.state_name()])
	await frames(60)
	check(p.state_name() == &"Seated", "did not stay seated")
	InputRouter.press_interact()
	await frames(40)
	check(p.state_name() == &"Walking", "could not get out of the tub (%s)" % p.state_name())

func test_falling_water_lands_in_the_pool() -> void:
	var pool: WaterVolume = world.get_node("Pool/PoolWater") as WaterVolume
	for path: String in ["Pool/PoolSim", "Pool/TubSim"]:
		var sim: WaterSim = world.get_node(path) as WaterSim
		var walls: Image = sim.field.get_image()
		check(walls.get_size() == sim.cells, "%s: basin map is %s, grid is %s" % [path, walls.get_size(), sim.cells])
		check(sim.wave_speed * WaterSim.STEP / sim.cell_size < 0.7, "%s would be unstable" % path)
		for i: int in range(0, sim.sources.size(), 2):
			var s: Vector4 = sim.sources[i]
			var cell: Vector2 = (Vector2(s.x, s.y) - sim.origin) / sim.cell_size
			@warning_ignore("integer_division")
			check(walls.get_pixel(int(cell.x), int(cell.y)).r > 0.5, "%s: source %d is outside the water" % [path, i / 2])
	for fall: String in ["Pool/FallSpray", "Pool/SlideSpray"]:
		var at: Vector3 = (world.get_node(fall) as Node3D).global_position
		check(pool.contains(Vector3(at.x, -0.2, at.z)), "%s is not over the pool" % fall)

func test_player_disturbs_the_water() -> void:
	var sim: WaterSim = world.get_node("Pool/PoolSim") as WaterSim
	var before: int = sim.touches
	p.teleport(Vector3(12.0, 1.6, 3.5), 0.0)
	await frames(100)
	var splashed: int = sim.touches - before
	check(splashed > 8, "jumping in touched the water only %d times" % splashed)
	before = sim.touches
	InputRouter.sim_move = Vector2(0, 1)
	await frames(60)
	InputRouter.clear_simulation()
	check(sim.touches - before > 60, "swimming left no wake (%d)" % (sim.touches - before))

func test_unseen_water_rests() -> void:
	# Nothing is ever on screen in a test, so only being in it keeps a water moving.
	var pool: WaterSim = world.get_node("Pool/PoolSim") as WaterSim
	var tub: WaterSim = world.get_node("Pool/TubSim") as WaterSim
	if DisplayServer.get_name() != "headless":
		return
	p.teleport(Vector3(0.6, 0.62, -3.0), 0.0)
	await frames(10)
	check(pool.resting and tub.resting, "the water moves with nobody to see it")
	p.teleport(Vector3(12.0, -0.6, 3.5), 0.0)
	await frames(30)
	check(not pool.resting and tub.resting, "she is in the pool and it stands still")

func test_every_seat() -> void:
	var seats: Array[Node] = []
	for scene: String in ["Cottage", "Annex", "Pool", "Garden"]:
		for n: Node in world.get_node(scene).get_children():
			if n is Seat:
				seats.append(n)
	check(seats.size() >= 20, "only %d seats" % seats.size())
	for n: Node in seats:
		var seat: Seat = n as Seat
		var stand: Vector3 = _standing_spot(seat)
		if stand == Vector3.INF:
			check(false, "%s/%s has no free floor around it" % [seat.get_parent().name, seat.name])
			continue
		p.teleport(stand, 0.0)
		await frames(6)
		stand = p.global_position
		p.sit(seat)
		await frames(26)
		check(p.state_name() == &"Seated", "%s did not seat the player" % seat.name)
		await get_up()
		await frames(17)
		check(p.is_grounded_state() and absf(p.global_position.y - (0.0 if seat.exit_offset != Vector3.ZERO else stand.y)) < 0.3, "%s/%s left the player %s at %s" % [seat.get_parent().name, seat.name, p.state_name(), p.global_position.snappedf(0.01)])

func _standing_spot(seat: Seat) -> Vector3:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = 0.28
	shape.height = 1.6
	for reach: float in [0.8, 1.1, 1.4, 1.9, 2.3]:
		for i: int in 16:
			var at: Vector3 = seat.global_position + Vector3(sin(i * TAU / 16.0), 0, cos(i * TAU / 16.0)) * reach
			var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.DOWN * 2.2, 1)
			var hit: Dictionary = space.intersect_ray(down)
			if hit.is_empty() or (hit["position"] as Vector3).y > seat.global_position.y - 0.85:
				continue
			var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
			q.shape = shape
			q.collision_mask = 1
			q.transform = Transform3D(Basis.IDENTITY, (hit["position"] as Vector3) + Vector3.UP * 0.9)
			if space.intersect_shape(q, 1).is_empty():
				return hit["position"] + Vector3.UP * 0.03
	return Vector3.INF

func test_lamps_switch() -> void:
	var lamps: Array[Node] = world.find_children("Switch", "Area3D", true, false)
	check(lamps.size() >= 6, "only %d lamps" % lamps.size())
	for n: Node in lamps:
		var lamp: Lamp = n as Lamp
		var light: Light3D = lamp.get_node(lamp.light_path) as Light3D
		var before: bool = light.visible
		lamp.interact(p)
		check(light.visible != before, "%s did not switch" % lamp.get_path())
		var shade: MeshInstance3D = lamp.get_node(lamp.shade_path) as MeshInstance3D
		check(is_equal_approx(float(shade.get_instance_shader_parameter(&"lit")), 1.0 if light.visible else 0.0), "%s: the shade doesn't match its light" % lamp.get_path())
		lamp.interact(p)

## The small things that make the rooms look lived in stay cheap, and stay on the furniture.
func test_lived_in_touches() -> void:
	for n: String in ["KitchenTouches", "HallTouches", "DiningTouches", "MugRed", "Yarn", "FairyLights", "MotesLiving", "MotesAttic", "MotesLibrary", "MotesGame", "LibraryLadder", "Darts", "PrintRobin", "PrintBalloon"]:
		var prop: Node = world.find_child(n, true, false)
		check(prop != null, "%s is missing" % n)
		if prop == null:
			continue
		for m: Node in prop.find_children("*", "MeshInstance3D", true, false):
			var mesh: MeshInstance3D = m as MeshInstance3D
			if String(mesh.name).begins_with("Fine"):
				check(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s casts shadows" % mesh.get_path())
				check(mesh.visibility_range_end > 0.0 and mesh.visibility_range_end < 30.0, "%s never fades out" % mesh.get_path())
	# The cups and plates stand on the tables: something solid lies just below each.
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	for n: String in ["MugRed", "MugGreen", "DiningTouches"]:
		var at: Vector3 = (world.find_child(n, true, false) as Node3D).global_position
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.DOWN * 0.6, 1))
		check(not hit.is_empty(), "%s has nothing under it" % n)

func test_no_holes_in_the_ground() -> void:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var missing: PackedStringArray = PackedStringArray()
	for ix: int in range(-34, 41, 2):
		for iz: int in range(-28, 47, 2):
			if Vector2(ix - 3, iz - 9).length() > 37.0:
				continue
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(ix + 0.13, 30, iz + 0.17), Vector3(ix + 0.13, -40, iz + 0.17), 1)
			if space.intersect_ray(q).is_empty():
				missing.append("(%d,%d)" % [ix, iz])
	check(missing.is_empty(), "no ground at " + ", ".join(missing))

func test_boundary_holds() -> void:
	for i: int in 6:
		var a: float = i * TAU / 6.0 + 0.3
		var at: Vector3 = Vector3(3 + sin(a) * 34.0, 30, 9 + cos(a) * 34.0)
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 70.0, 1)
		var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
		p.teleport(hit["position"] + Vector3.UP * 0.1, a + PI)
		InputRouter.sim_move = Vector2(0, 1)
		InputRouter.sim_run = true
		await frames(200)
		InputRouter.clear_simulation()
		check(Vector2(p.global_position.x - 3.0, p.global_position.z - 9.0).length() < 39.5, "left the hill at %s" % p.global_position.snappedf(0.1))

func test_fireplace_is_huge_and_alive() -> void:
	var fire: Fireplace = world.get_node(^"Cottage/Hearth") as Fireplace
	check(fire != null, "the cottage has a fireplace")
	check(fire.sim.extent.z >= 1.5 and fire.sim.logs.size() >= 12, "it is over 1.5 m wide and stacked with logs")
	check(fire.sim.grate > 0.2 and fire.sim.flame_top < 0.9, "only embers under the grate, flames well below the lintel")
	p.global_position = Vector3(1.2, 0.65, -4.9)
	p.velocity = Vector3.ZERO
	var before: int = fire.crackles_heard + fire.pops_heard
	await frames(60 * 12)
	check(fire.crackles_heard + fire.pops_heard > before + 3, "bark crackles by itself (%d in 12 s)" % (fire.crackles_heard + fire.pops_heard - before))
	var pops: int = fire.pops_heard
	fire.stir()
	check(fire.pops_heard > pops and not fire.can_stir(), "stirring makes the logs burst")
	await frames(60 * 3)
	check(fire.can_stir(), "it can be stirred again after a moment")

func test_player_cannot_walk_into_the_fire() -> void:
	p.global_position = Vector3(1.4, 0.65, -4.95)
	p.velocity = Vector3.ZERO
	p.rotation.y = -PI / 2.0
	InputRouter.sim_move = Vector2(0, 1)
	await frames(120)
	InputRouter.clear_simulation()
	check(p.global_position.x > 1.9, "reached the hearth (%.2f)" % p.global_position.x)
	check(p.global_position.x < 2.75, "stopped before the flames (%.2f)" % p.global_position.x)

func test_fire_pit_burns_in_the_wind() -> void:
	var fire: Campfire = world.get_node(^"Garden/FirePit") as Campfire
	check(fire != null, "no fire pit")
	if fire == null:
		return
	p.teleport(Vector3(20.6, 0.1, 0.4), 0.0)
	var calm: float = 9.0
	var windy: float = 0.0
	var crackled: int = fire.crackles_heard + fire.pops_heard
	for i: int in 40:
		await frames(15)
		calm = minf(calm, fire.breeze.length())
		windy = maxf(windy, fire.breeze.length())
	check(windy > calm + 0.15 and windy < 1.6, "breeze ran from %.2f to %.2f m/s" % [calm, windy])
	check(fire.crackles_heard + fire.pops_heard > crackled, "no crackling in ten seconds")
	check(fire.can_stir(), "cannot be stirred")
	var popped: int = fire.pops_heard
	fire.stir()
	check(fire.pops_heard > popped, "stirring made no pops")
	# Without a graphics card, or from far away, the simple flames take over.
	check(fire.far_flames.visible != fire.flames.visible, "both or neither kind of flame shown")
	for l: Vector4 in fire.sim.logs:
		check(Vector2(l.x, l.z).length() + l.w * 0.5 < 0.47 and l.y > 0.25, "a log sticks out of the pit at %s" % l)

## Every printed spine and cover on the shelves has to be a book from the checked list, with its title and author.
func test_every_book_has_a_title_and_author() -> void:
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/books.json"))
	var plain: Array[Rect2] = []
	for r: Array in (list["swatches"] as Dictionary).values():
		plain.append(Rect2(r[0], r[1], r[2], r[3]).grow(0.0005))
	var printed: Array[Rect2] = []
	var owner_of: PackedInt32Array = []
	var titles: Dictionary = {}
	for b: Dictionary in list["books"]:
		check(String(b["title"]).length() > 0 and String(b["author"]).length() > 1, "book %s has no title or author" % b["id"])
		check(not titles.has(b["title"]), "%s is listed twice" % b["title"])
		titles[b["title"]] = true
		for r: Variant in [b["spine"], b["front"]]:
			if r != null:
				printed.append(Rect2(r[0], r[1], r[2], r[3]).grow(0.0002))
				owner_of.append(int(b["id"]))
	var shown: Dictionary = {}
	var lost: int = 0
	var cases: int = 0
	for node: Node in world.find_children("BooksNear*", "MeshInstance3D", true, false):
		cases += 1
		var seen: Dictionary = {}
		var arrays: Array = (node as MeshInstance3D).mesh.surface_get_arrays(0)
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i: int in range(0, index.size(), 3):
			var c: Vector2 = (uv[index[i]] + uv[index[i + 1]] + uv[index[i + 2]]) / 3.0
			var key: Vector2i = Vector2i(c * Vector2(2048, 3072))
			if seen.has(key):
				continue
			seen[key] = true
			if plain.any(func(r: Rect2) -> bool: return r.has_point(c)):
				continue
			var found: bool = false
			for j: int in printed.size():
				if printed[j].has_point(c):
					shown[owner_of[j]] = true
					found = true
					break
			lost += 0 if found else 1
	check(cases >= 14, "only %d sets of books found" % cases)
	check(lost == 0, "%d faces show something that is not a book" % lost)
	check(shown.size() > 450, "only %d different titles on show" % shown.size())

## Nobody owns the same book twice in one room.
func test_no_book_repeats_in_a_room() -> void:
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/books.json"))
	var rooms: Dictionary = {
		"attic": ["attic_shelves", "attic_shelves_b", "attic_shelves_c", "attic_low", "attic_low_b", "book_stack_c", "tray_b"],
		"living room": ["joinery", "joinery_fire", "book_stack", "book_stack_b", "book_stack_d", "tray"],
		"library": ["library_shelves", "book_stack_f"], "game room": ["tv_shelves", "book_stack_e"],
	}
	for room: String in rooms:
		var here: Dictionary = {}
		for piece: String in rooms[room]:
			check((list["placed"] as Dictionary).has(piece), "%s has no books" % piece)
			for id: float in list["placed"][piece]:
				check(not here.has(id), "%s is in the %s twice" % [list["books"][int(id)]["title"], room])
				here[id] = true
	check((list["placed"]["attic_shelves"] as Array).size() > 80, "the attic bookcase is not full")

## Ten people can sit down to dinner on the roof, and there's room to walk round them all.
func test_terrace_table() -> void:
	var table: Node3D = world.get_node(^"Annex/DiningTerrace") as Node3D
	var c: Vector3 = table.global_position
	var seats: int = 0
	for n: Node in world.get_node(^"Annex").get_children():
		if n is Seat and (n as Seat).global_position.y > 6.9 and ((n as Seat).global_position - c).length() < 2.6:
			seats += 1
	check(seats == 10, "%d seats at the table" % seats)
	# All the way round, starting where the stairs come up.
	p.teleport(Vector3(9.9, 6.05, -8.9), 0.0)
	await frames(10)
	if await _walk([Vector3(9.9, 6, -6.7), c + Vector3(2.75, 0, 1.4), c + Vector3(0, 0, 1.5), c + Vector3(-2.6, 0, 1.0), c + Vector3(-2.7, 0, -1.3), c + Vector3(0, 0, -1.6), c + Vector3(2.6, 0, -1.6)], false):
		_near(p.global_position.y, 6.0, 0.1, "terrace floor")
	# Walking straight at the table stops at the chairs.
	p.teleport(c + Vector3(0.4, 0.05, 2.1), 0.0)
	InputRouter.sim_move = Vector2(0, 1)
	await frames(150)
	InputRouter.clear_simulation()
	check(p.global_position.z > c.z + 0.6 and absf(p.global_position.y - 6.0) < 0.1, "walked into the table: %s" % p.global_position.snappedf(0.01))

## Three stools, room to serve behind the bar, and no way through it.
func test_bar() -> void:
	var bar: Node3D = world.get_node(^"Annex/Bar") as Node3D
	var stools: int = 0
	for n: Node in world.get_node(^"Annex").get_children():
		if n is Seat and absf((n as Seat).global_position.x - 6.29) < 0.05 and (n as Seat).global_position.y > 4.0:
			stools += 1
	check(stools == 3, "%d stools" % stools)
	p.teleport(Vector3(6.85, 3.05, -3.3), 0.0)
	await frames(10)
	if await _walk([Vector3(5.6, 3, -3.35), Vector3(5.02, 3, -3.5), Vector3(5.02, 3, -5.9), Vector3(5.02, 3, -3.5)], false, 0.25):
		_near(p.global_position.y, 3.0, 0.08, "floor behind the bar")
	p.teleport(Vector3(5.02, 3.05, -5.1), -PI / 2.0)
	InputRouter.sim_move = Vector2(0, 1)
	await frames(120)
	InputRouter.clear_simulation()
	check(p.global_position.x < bar.global_position.x and absf(p.global_position.y - 3.0) < 0.1, "walked through the bar: %s" % p.global_position.snappedf(0.01))

## Free floor of at least 0.9 m on all four sides of the table and its chairs.
func test_terrace_clearance() -> void:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var c: Vector3 = (world.get_node(^"Annex/DiningTerrace") as Node3D).global_position
	var strip: BoxShape3D = BoxShape3D.new()
	for side: Array in [[Vector3(0, 0, 1.50), Vector3(3.6, 1.2, 0.9)], [Vector3(0, 0, -1.50), Vector3(3.6, 1.2, 0.9)], [Vector3(-2.65, 0, 0), Vector3(0.9, 1.2, 2.2)], [Vector3(2.65, 0, 0), Vector3(0.9, 1.2, 2.2)]]:
		strip.size = side[1]
		var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		q.shape = strip
		q.collision_mask = 1
		q.transform = Transform3D(Basis.IDENTITY, c + (side[0] as Vector3) + Vector3.UP * 0.75)
		for hit: Dictionary in space.intersect_shape(q, 4):
			check(false, "%s is in the way at %s" % [(hit["collider"] as Node).get_parent().get_parent().name, side[0]])

## On the Mobile renderer each lamp belongs to one room, so no room loses its own lamps to the neighbours'.
func test_light_zones() -> void:
	var zones: LightZones = world.get_node(^"LightZones") as LightZones
	var outdoors: int = 1 << (LightZones.FIRST_BIT + zones.zones.size())
	var attic: int = zones.zone_bit(Vector3(0, 5.0, -3))
	check(attic != zones.zone_bit(Vector3(0, 2.0, -3)), "attic and living room share a zone")
	check(zones.zone_bit(Vector3(0, 1.0, 20)) == 1 << (LightZones.FIRST_BIT + zones.zones.size()), "the garden is a room")
	check(zones.bits_of(AABB(Vector3(-1, 3.5, -4), Vector3(2, 1, 2))) == attic, "a thing in the attic is lit from elsewhere")
	for zone: AABB in zones.zones:
		check(zones.zone_bit(zone.get_center()) != outdoors, "a room counts as outdoors")
	var terrace: int = zones.zone_bit(Vector3(8, 7.0, -5))
	for part: String in ["Cottage/Structure:BoardsAttic:%d" % attic, "Annex/Structure:Floors:%d" % terrace]:
		var want: PackedStringArray = part.split(":")
		var lit: bool = false
		for floor_part: Node in world.get_node(want[0]).find_children(want[1] + "*", "MeshInstance3D", true, false):
			var tile: MeshInstance3D = floor_part as MeshInstance3D
			lit = lit or zones.bits_of(tile.global_transform * tile.get_aabb()) & int(want[2]) != 0
		check(lit, "%s isn't lit by the lamps standing on it" % want[1])
	check(zones.bits_of(AABB(Vector3(-1, 1, -4), Vector3(2, 4, 2))) & attic != 0, "a thing through two floors isn't lit upstairs")

# --- Plants ----------------------------------------------------------------

## Every plant in the garden has its own spring, and every room has something growing in it.
func test_every_plant_has_a_place() -> void:
	var g: Greenery = Greenery.current
	check(g != null and g.count > 15000, "only %d plants" % (g.count if g != null else 0))
	if g == null:
		return
	check(g.table.size() == g.count * Greenery.STRIDE, "the plant table is ragged")
	var bad: int = 0
	var kinds: Dictionary = {}
	for i: int in range(1, g.count):
		var k: int = i * Greenery.STRIDE
		kinds[g.kind_of(i)] = true
		if g.table[k + 3] == 0.0 or g.table[k + 4] <= 0.0 or g.table[k + 5] <= 0.0 or not g.root_of(i).is_finite():
			bad += 1
	check(bad == 0, "%d plants have no height, spring or place" % bad)
	check(kinds.size() == Greenery.Kind.size(), "only %d kinds of plant" % kinds.size())
	var rooms: Dictionary = {"living room": AABB(Vector3(-4, 0.4, -3.2), Vector3(8, 2.6, 3.2)), "kitchen": AABB(Vector3(-4, 0.4, -6.9), Vector3(8, 2.6, 3.6)),
		"attic": AABB(Vector3(-4, 3.3, -7), Vector3(8, 4, 7)), "game room": AABB(Vector3(4, 2.9, -9), Vector3(8, 3, 9)),
		"library": AABB(Vector3(4, -0.2, -9), Vector3(8, 3, 9)), "terrace": AABB(Vector3(4, 5.6, -9), Vector3(8, 3, 9))}
	for room: String in rooms:
		var found: int = 0
		for node: Node in get_tree().get_nodes_in_group(&"house_plants"):
			var plant: HousePlant = node as HousePlant
			check(plant.number > 0 and plant.number < g.count, "%s has no number" % plant.name)
			if (rooms[room] as AABB).has_point(plant.global_position):
				found += 1
		check(found > 0, "nothing grows in the %s" % room)

## The gust that bends one plant reaches the next one downwind a moment later.
func test_wind_travels() -> void:
	var b: Breeze = Breeze.current
	var near: Vector3 = b.origin
	var further: Vector3 = near + Vector3(b.way.x, 0.0, b.way.y) * Breeze.PACE * 2.0
	var before: Vector2 = b.at(near)
	var moved: float = 0.0
	var start: float = b._time
	while b._time - start < 2.0:
		await get_tree().process_frame
		moved = maxf(moved, b.at(near).distance_to(before))
	check(b.at(further).distance_to(before) < 0.12, "the gust changed on the way: %s became %s" % [before, b.at(further)])
	check(moved > 0.01, "the wind stands still")

## Walking through the rose bed rustles it and shakes petals loose; the plants forget the player again.
func test_walking_through_the_roses() -> void:
	var g: Greenery = Greenery.current
	var fx: PlantFx = world.get_node(^"PlantFx") as PlantFx
	var seen: Dictionary = {}
	var note: Callable = func(_plant: int, kind: Greenery.Kind, _speed: float) -> void: seen[kind] = true
	g.brushed.connect(note)
	var before: int = fx.shed
	p.teleport(Vector3(-0.9, 0.3, 9.9), 0.0)
	await frames(20)
	await _walk([Vector3(2.0, 0, 10.9), Vector3(-0.9, 0, 9.9), Vector3(2.0, 0, 10.9)], false)
	g.brushed.disconnect(note)
	check(seen.has(Greenery.Kind.SHRUB) or seen.has(Greenery.Kind.ROSE), "no bush noticed: %s" % [seen.keys()])
	check(fx.shed > before, "no petals fell")
	p.teleport(Vector3(0.1, 0.65, -1.7), 0.0)
	await frames(20)
	for i: int in g.touching:
		check(g.kind_of(i) == Greenery.Kind.HOUSE or g.kind_of(i) == Greenery.Kind.HANGING, "still touching a garden plant indoors")

## Every houseplant answers a hand, and the old oak drops leaves when shaken.
func test_plants_answer_a_hand() -> void:
	var g: Greenery = Greenery.current
	var fx: PlantFx = world.get_node(^"PlantFx") as PlantFx
	var heard: Array[int] = []
	var note: Callable = func(plant: int, _kind: Greenery.Kind, _speed: float) -> void: heard.append(plant)
	g.brushed.connect(note)
	var touches: Array[Node] = world.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return n is PlantTouch)
	check(touches.size() > 15, "only %d plants can be touched" % touches.size())
	for node: Node in touches:
		heard.clear()
		var area: PlantTouch = node as PlantTouch
		check(area.prompt() != "", "%s has no prompt" % area.get_path())
		area.interact(p)
		check(heard.size() == 1, "%s did not move" % area.get_path())
	g.brushed.disconnect(note)
	var before: int = fx.shed
	(world.get_node(^"OldOak") as TreeShake).interact(p)
	await until(func() -> bool: return fx.shed >= before + 14, 400)
	check(fx.shed >= before + 14, "the oak let go of %d leaves" % (fx.shed - before))
