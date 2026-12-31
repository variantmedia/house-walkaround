extends TestCase
## Her and the things around her: nothing of her goes through what is drawn, her hands lie on what they touch, and soft
## ground and water show that she was there. touch_audit.gd looks at far more places, for when this is worked on.

var place: Node3D
var p: Player
var her: Person
var look: TouchLook

func before_each() -> void:
	InputRouter.clear_simulation()
	if place == null:
		place = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		get_tree().root.add_child.call_deferred(place)
		await frames(4)
		p = place.get_node(^"Player") as Player
		her = p.person
		look = TouchLook.new()
		add_child(look)
		look.begin(place)
		for d: Node in get_tree().get_nodes_in_group(&"doors"):
			(d as Door).shut()
	her.hands.always = false

func _put(at: Vector3, yaw: float) -> void:
	InputRouter.clear_simulation()
	if p.state_name() == &"Seated":
		p.change_state(&"Walking")
	look.probe.feel(AABB(at - Vector3(3.0, 1.0, 3.0), Vector3(6.0, 3.4, 6.0)))
	p.teleport(at, deg_to_rad(yaw))
	await frames(6)

func test_what_she_feels_is_what_is_drawn() -> void:
	# Something was moved, or is new, since models/touch.res was made: run tools/bake_touch.tscn.
	var all: Touchable = load(Touchable.PATH) as Touchable
	var moved: int = 0
	for path: NodePath in all.made_from:
		var m: MeshInstance3D = place.get_node_or_null(path) as MeshInstance3D
		var box: AABB = all.made_from[path]
		var now: AABB = m.global_transform * m.get_aabb() if m != null else AABB()
		if m == null or now.position.distance_to(box.position) > 0.01 or now.end.distance_to(box.end) > 0.01:
			moved += 1
			check(moved > 5, "%s is not where she would feel it: run tools/bake_touch.tscn" % path)
	check(all.made_from.size() > 200, "she can only feel %d things" % all.made_from.size())
	check(TouchWorld.current != null and await until(func() -> bool: return TouchWorld.current.ready_everywhere, 900), "not all of it was ready after 15 seconds")

func test_an_open_door_is_felt_where_it_is() -> void:
	var door: Door = null
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		if d.name == &"FrontDoor":
			door = d as Door
	await _put(Vector3(-0.8, 0.62, -1.85), 0.0)
	var leaf: Node3D = door.get_node(^"Leaf") as Node3D
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	ray.collision_mask = TouchWorld.LAYER
	ray.hit_back_faces = true
	var box: AABB = AABB()
	for m: Node in leaf.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (leaf.global_transform.affine_inverse() * (m as MeshInstance3D).global_transform) * (m as MeshInstance3D).get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	var thin: Vector3 = Vector3.ZERO
	thin[box.size.min_axis_index()] = 0.4
	for open: bool in [false, true]:
		if open:
			door.interact(p)
			await frames(150)
		ray.from = leaf.global_transform * (box.get_center() + thin)
		ray.to = leaf.global_transform * (box.get_center() - thin)
		check(not place.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "%s, there is no door where it is drawn" % ("open" if open else "shut"))
	door.interact(p)
	await frames(120)

## Walks her into things all over, as anyone will. A quarter of the places each, so that they can run side by side.
func test_nothing_goes_through_1() -> void:
	await _walk_into(0)

func test_nothing_goes_through_2() -> void:
	await _walk_into(1)

func test_nothing_goes_through_3() -> void:
	await _walk_into(2)

func test_nothing_goes_through_4() -> void:
	await _walk_into(3)

## Where from, and which way.
const WALKS: Array[Array] = [
	[Vector3(-2.45, 0.62, -5.65), -5.0], [Vector3(-3.45, 0.62, -5.9), 104.0], [Vector3(-0.7, 0.62, -5.65), -16.0], [Vector3(-2.2, 0.62, -5.4), -47.0],
	[Vector3(7.3, 3.02, -2.9), -76.0], [Vector3(10.3, 3.02, -4.9), 152.0], [Vector3(5.55, 3.02, -2.9), 90.0], [Vector3(10.55, 3.02, -3.4), 141.0],
	[Vector3(5.55, 3.02, -8.15), -12.0], [Vector3(6.55, 3.02, -3.65), 93.0], [Vector3(-0.95, 3.86, -0.9), -119.0], [Vector3(-0.2, 3.86, -0.9), 73.0],
	[Vector3(0.6, 0.62, -3.0), 45.0], [Vector3(1.2, 0.65, -2.0), -120.0], [Vector3(-0.8, 0.62, -1.85), 80.0], [Vector3(0.0, 0.05, 1.0), 0.0],
]

func _walk_into(part: int) -> void:
	look.frames_seen = 0
	look.frames_bad = 0
	var far: int = 0
	for l: Array in TouchLook.LIMBS:
		look.tallies[l[0]] = TouchLook.Tally.new()
	for i: int in range(part, WALKS.size(), 4):
		await _put(WALKS[i][0], WALKS[i][1])
		InputRouter.sim_move = Vector2(0.15, 1.0)
		for f: int in 120:
			if f == 90:
				InputRouter.sim_move = Vector2.ZERO
			await frames(1)
			if f % 5 == 0:
				look.see(f)
	var worst: String = ""
	var deepest: float = 0.0
	for l: Array in TouchLook.LIMBS:
		var t: TouchLook.Tally = look.tallies[l[0]]
		far += t.over_20
		if t.worst > deepest:
			deepest = t.worst
			worst = "her %s %.1f cm in %s" % [l[0], t.worst * 100.0, t.worst_at]
	var bad: float = float(look.frames_bad) / maxi(look.frames_seen, 1)
	print("     in something by 5 mm in %.0f%% of %d looks; parts of her in by 2 cm: %d; most: %s" % [bad * 100.0, look.frames_seen, far, worst])
	check(bad < 0.30, "some of her was in something in %.0f%% of the looks" % (bad * 100.0))
	check(far <= look.frames_seen * 0.16, "%d times a part of her was 2 cm in something" % far)

## Along the kitchen worktop her hand comes to lie on it: her palm on the wood and her fingers too.
func test_a_hand_slides_along_the_worktop() -> void:
	her.hands.always = true
	await _put(Vector3(2.0, 0.62, -5.77), 90.0)
	InputRouter.sim_move = Vector2(0.0, 0.8)
	var lay: int = 0
	var worst: float = 0.0
	var fewest: int = 5
	for i: int in 90:
		await frames(1)
		for k: int in 2:
			var h: PersonReach.Hand = her.hands.hands[k]
			if h.on != PersonReach.On.TOP or h.in_ < 1.0:
				continue
			lay += 1
			worst = maxf(worst, _deepest(k))
			if lay > 6:
				fewest = mini(fewest, _on_it(k))
	check(lay > 20, "her hand was on the worktop for %d frames" % lay)
	check(worst < 0.008, "her hand was %.1f cm in the worktop" % (worst * 100.0))
	check(fewest >= 3, "only %d of her fingers lay on it" % fewest)

## Walked up against something and on, she puts her palms to it.
func test_palms_meet_what_she_walks_into() -> void:
	await _put(Vector3(-3.45, 0.62, -5.9), 104.0)
	InputRouter.sim_move = Vector2(0.0, 1.0)
	await frames(75)
	var up: int = 0
	for k: int in 2:
		if her.hands.hands[k].on == PersonReach.On.AHEAD:
			up += 1
			check(_deepest(k) < 0.008, "hand %d is %.1f cm in the wall" % [k, _deepest(k) * 100.0])
	check(up == 2, "%d hands went up to the wall" % up)
	InputRouter.sim_move = Vector2.ZERO
	await frames(70)
	check(her.hands.hands[0].in_ + her.hands.hands[1].in_ <= 0.0, "her hands stayed on the wall")

## How far any of a hand is in what is drawn.
func _deepest(k: int) -> float:
	var out: float = 0.0
	for l: Array in [TouchLook.LIMBS[k], TouchLook.LIMBS[2 + k]]:
		var t: TouchLook.Tally = TouchLook.Tally.new()
		look.measure(l, t, 0)
		out = maxf(out, t.worst)
	return out

## How many of its fingertips are within 6 mm of something.
func _on_it(k: int) -> int:
	var many: int = 0
	var s: String = "_" + String(PersonBody.SIDES[k])
	var points: Dictionary[String, float] = {}
	for f: String in ["index", "middle", "ring", "little", "thumb"]:
		points[f] = INF
		for v: Vector3 in look.shape.part(&"Skin", [f + "2" + s, f + "3" + s] as Array[String], 3):
			var hit: Dictionary = look.probe.ray(v + Vector3.UP * 0.03, v + Vector3.DOWN * 0.03)
			if not hit.is_empty():
				points[f] = minf(points[f], absf((hit["position"] as Vector3).y - v.y))
		if points[f] < 0.006:
			many += 1
	return many

## Left alone close to something, what holds her off it may not tremble. Her own small movements are hers.
func test_she_rests_without_trembling() -> void:
	for w: int in [0, 1, 7, 9]:
		await _put(WALKS[w][0], WALKS[w][1])
		InputRouter.sim_move = Vector2(0.0, 1.0)
		await frames(60)
		InputRouter.sim_move = Vector2.ZERO
		await frames(120)
		var was: PackedVector3Array = PackedVector3Array()
		var steps: PackedVector3Array = PackedVector3Array()
		var from: Vector3 = p.global_position
		var shaken: int = 0
		for i: int in 120:
			await frames(1)
			var now: PackedVector3Array = PackedVector3Array()
			for l: PersonTouch.Limb in her.touch.arms:
				now.append_array([l.joint_seen.at, l.end_seen.at])
			for l: PersonTouch.Limb in her.touch.legs:
				now.append_array([l.joint, l.end])
			var by: PackedVector3Array = PackedVector3Array()
			for k: int in was.size():
				by.append(now[k] - was[k])
				shaken += 1 if not steps.is_empty() and by[k].distance_to(steps[k]) > 0.003 else 0
			was = now
			steps = by
		check(shaken < 12, "place %d: at rest she was moved with a jerk %d times in two seconds" % [w, shaken])
		check(p.global_position.distance_to(from) < 0.005, "place %d: at rest she slid %.1f cm" % [w, p.global_position.distance_to(from) * 100.0])

## Stood on a stair any way round, each boot finds a tread of its own: none is in the riser, and none hangs in the air.
func test_she_stands_on_a_stair() -> void:
	var inside: int = 0
	var looks: int = 0
	var worst: float = 0.0
	# At the foot of the cottage's, and halfway up the annex's.
	for i: int in 12:
		await _put(Vector3(-3.36, 0.71, -5.61) if i < 6 else Vector3(6.46, 3.95, -9.3), [0.0, 40.0, 90.0, 135.0, 180.0, -60.0][i % 6])
		await frames(90)
		for again: int in 5:
			await frames(4)
			for n: int in range(12, 16):
				var t: TouchLook.Tally = TouchLook.Tally.new()
				look.measure(TouchLook.LIMBS[n], t, 0)
				looks += 1
				inside += 1 if t.worst > 0.02 else 0
				worst = maxf(worst, t.worst)
	print("     a leg or a foot 2 cm in the stairs in %d of %d looks, at most %.1f cm" % [inside, looks, worst * 100.0])
	check(inside <= looks * 0.05, "on a stair her legs or feet were in it in %d of %d looks" % [inside, looks])

## Walks her along low things her body goes past, a shelf, a basket and two low tables, and looks at her legs.
func test_her_feet_go_round_what_is_low() -> void:
	var inside: int = 0
	var looks: int = 0
	var worst: float = 0.0
	for id: String in ["LibraryShelves", "WickerBasket012", "DrumTable", "CoffeeTable"]:
		var thing: Node3D = place.get_node("Annex/" + id) as Node3D
		var box: AABB = AABB(thing.global_position, Vector3.ZERO)
		for m: Node in thing.find_children("*", "MeshInstance3D", true, false):
			box = box.merge((m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb())
		var middle: Vector3 = box.get_center()
		for turn: int in 8:
			# At its edge and not its middle, so that she is led along it.
			var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 8.0)
			var at: Vector3 = Vector3(middle.x, box.position.y + 0.02, middle.z) - way * (absf(way.x) * box.size.x * 0.5 + absf(way.z) * box.size.z * 0.5 + 0.75) + way.cross(Vector3.UP) * 0.22
			if not p.can_stand_at(at):
				continue
			await _put(at, rad_to_deg(atan2(-way.x, -way.z)))
			InputRouter.sim_move = Vector2(0.0, 1.0)
			for f: int in 15:
				await frames(5)
				for n: int in range(12, 16):
					var t: TouchLook.Tally = TouchLook.Tally.new()
					look.measure(TouchLook.LIMBS[n], t, 0)
					looks += 1
					inside += 1 if t.worst > 0.02 else 0
					worst = maxf(worst, t.worst)
			InputRouter.sim_move = Vector2.ZERO
	print("     a leg or a foot 2 cm in something low in %d of %d looks, at most %.1f cm" % [inside, looks, worst * 100.0])
	check(looks > 600, "she got to too few places: %d looks" % looks)
	check(inside <= looks * 0.02, "walking past low things her legs or feet were in them in %d of %d looks" % [inside, looks])

## Over the rim and down the slide, her legs lie in the chute and not through it.
func test_her_legs_lie_in_the_slide() -> void:
	var slide: Waterslide = null
	for n: Node in place.find_children("*", "Path3D", true, false):
		if n is Waterslide:
			slide = n as Waterslide
	check(slide != null, "no slide")
	if slide == null:
		return
	var way: Vector3 = slide.direction_at(0.0)
	await _put(slide.rider_position(0.0) - Vector3(way.x, 0.0, way.z).normalized() * 0.4, rad_to_deg(atan2(-way.x, -way.z)))
	p.ride_slide(slide)
	var inside: int = 0
	var looks: int = 0
	var worst: float = 0.0
	while p.state_name() == &"SlideRiding" and looks < 2000:
		await frames(4)
		if p.state_name() != &"SlideRiding":
			break
		for n: int in range(12, 16):
			var t: TouchLook.Tally = TouchLook.Tally.new()
			look.measure(TouchLook.LIMBS[n], t, 0)
			looks += 1
			inside += 1 if t.worst > 0.03 else 0
			worst = maxf(worst, t.worst)
	print("     a leg or a foot 3 cm in the slide in %d of %d looks, at most %.1f cm" % [inside, looks, worst * 100.0])
	check(looks > 100, "she was hardly on it: %d looks" % looks)
	check(inside <= looks * 0.02, "on the slide her legs or feet were through it in %d of %d looks" % [inside, looks])

## Asked to ride from beside the tub, she walks round to its step and gets in there, and not through its side.
func test_she_gets_into_the_slide_over_its_step() -> void:
	var entry: SlideEntry = place.find_children("*", "SlideEntry", true, false)[0] as SlideEntry
	for at: Vector3 in [Vector3(10.4, 3.05, -5.2), Vector3(10.7, 3.05, -5.6), Vector3(10.7, 3.05, -3.8), Vector3(9.7, 3.05, -3.4)]:
		var to: Vector3 = entry.global_position - at
		await _put(at, rad_to_deg(atan2(-to.x, -to.z)))
		await frames(20)
		p.aim_at(entry)
		InputRouter.interact_pressed.emit()
		var worst: float = 0.0
		var riding: int = 0
		for i: int in 200:
			await frames(2)
			riding += 1 if p.state_name() == &"SlideRiding" else 0
			if riding > 45:
				break
			for n: int in range(9, 16):
				var t: TouchLook.Tally = TouchLook.Tally.new()
				look.measure(TouchLook.LIMBS[n], t, 0)
				worst = maxf(worst, t.worst)
		check(riding > 45, "from %s she never got in: she is at %s" % [at, p.global_position.snappedf(0.01)])
		check(worst < 0.025, "getting in from %s she went %.1f cm through the tub" % [at, worst * 100.0])

## At a dining table, a coffee table and the bar, however she sits, she stays out of it.
func test_she_sits_at_tables_and_not_in_them() -> void:
	for path: NodePath in [^"Cottage/Seat", ^"Cottage/Seat4", ^"Cottage/Seat10", ^"Annex/Seat5", ^"Annex/Seat6", ^"Annex/Seat8"]:
		var seat: Seat = place.get_node(path) as Seat
		check(seat != null, "no seat at %s" % path)
		if seat == null:
			continue
		await _put(seat.eye_position() + Basis(Vector3.UP, seat.facing_yaw()) * Vector3(0.0, -1.0, -0.8), rad_to_deg(seat.facing_yaw()))
		look.probe.feel(AABB(seat.eye_position() - Vector3(2.0, 1.8, 2.0), Vector3(4.0, 3.0, 4.0)))
		p.sit(seat)
		check(await until(func() -> bool: return her.is_sat(), 500), "she never sat down at %s" % path)
		for manner: int in 3:
			her.make_comfortable(manner, manner)
			her.set(&"_next_seat_habit", INF)
			await frames(110)
			for l: Array in TouchLook.LIMBS:
				var foot: bool = String(l[0]).begins_with("foot") or String(l[0]).begins_with("calf")
				if foot or String(l[0]).begins_with("trunk") or String(l[0]).begins_with("forearm") or String(l[0]).begins_with("upperarm") or String(l[0]).begins_with("palm"):
					var t: TouchLook.Tally = TouchLook.Tally.new()
					look.measure(l, t, 0)
					check(t.worst < (0.025 if foot else 0.008), "at %s, hands %d, her %s is %.1f cm in %s" % [path, manner, l[0], t.worst * 100.0, t.worst_at])
		p.change_state(&"Walking")

func test_soft_ground_keeps_the_mark_of_her_boots() -> void:
	var marks: GroundMarks = place.get_node(^"GroundMarks") as GroundMarks
	var director: GraphicsDirector = get_tree().get_first_node_in_group(&"graphics_director") as GraphicsDirector
	# Boards show nothing, a rug and grass do.
	await _put(Vector3(-5.5, 1.2, 14.0), 180.0)
	marks.laid.clear()
	InputRouter.sim_move = Vector2(0, 1)
	await frames(100)
	InputRouter.sim_move = Vector2.ZERO
	check(marks.laid.size() >= 3, "on grass she left %d marks" % marks.laid.size())
	for m: Dictionary in marks.laid:
		check(GroundMarks.GROUND.has(m["on"]), "a mark on %s" % m["on"])
	# Until both her feet are down.
	await frames(40)
	director.set(&"_time", director.game_time() + 400.0)
	await frames(3)
	check(not marks.visible and marks.laid.is_empty(), "long after, the marks are still drawn")
	await _put(Vector3(0.0, 0.05, 1.6), 180.0)
	marks.laid.clear()
	InputRouter.sim_move = Vector2(0, 1)
	await frames(60)
	InputRouter.sim_move = Vector2.ZERO
	check(marks.laid.is_empty(), "stone took %d marks" % marks.laid.size())

func test_grass_goes_down_under_her_own_feet() -> void:
	await _put(Vector3(-5.5, 1.2, 14.0), 180.0)
	InputRouter.sim_move = Vector2(0, 1)
	var down: int = 0
	for i: int in 90:
		await frames(1)
		var feet: Array[Vector4] = Greenery.current.get(&"_feet")
		for k: int in 2:
			if feet[k].w < 0.5:
				continue
			down += 1
			var foot: Vector3 = her.frame() * her.body.ball_of(k)
			check(Vector2(foot.x - feet[k].x, foot.z - feet[k].z).length() < 0.09, "grass is pressed %.0f cm from her foot" % (Vector2(foot.x - feet[k].x, foot.z - feet[k].z).length() * 100.0))
	check(down > 40, "her feet pressed the grass for only %d frames" % down)
