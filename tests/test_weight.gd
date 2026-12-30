extends TestCase
## That she weighs something: she leans on what is there and touches it without sinking in, and stopping, turning,
## sitting down and getting up each carry her a little too far and let her come back.

const HAND: Array[String] = ["hand_", "index1_", "index2_", "index3_", "middle1_", "middle2_", "middle3_", "ring1_", "ring2_", "ring3_", "little1_", "little2_", "little3_"]
const THUMB: Array[String] = ["thumb1_", "thumb2_", "thumb3_"]
const SLEEVE: Array[String] = ["forearm_", "forearm_twist_", "hand_"]

var place: Node3D
var p: Player
var her: Person
var probe: MeshProbe
var shape: PersonShape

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

func _put(at: Vector3, yaw: float) -> void:
	InputRouter.clear_simulation()
	p.teleport(at, yaw)
	her.soak = 0.0
	her.set(&"_next_habit", 9999.0)

func before_each() -> void:
	InputRouter.clear_simulation()

func _names(of: Array[String], k: int) -> Array[String]:
	var out: Array[String] = []
	for n: String in of:
		out.append(n + "lr"[k])
	return out

## How far some of her is over what lies beneath it: the least, and below 0 if she is in it.
func _over(points: PackedVector3Array, out: Vector3) -> float:
	var least: float = INF
	for v: Vector3 in points:
		var y: float = probe.under(v + Vector3.UP * 0.09, 0.22)
		if not is_finite(y) or v.y - y > least:
			continue
		var gap: float = v.y - y
		if gap < -0.003:
			# Below the top but beyond its edge a finger may only be brushing the side.
			for way: Vector3 in [out, -out, out.cross(Vector3.UP), -out.cross(Vector3.UP)]:
				var hit: Dictionary = probe.ray(v + way * 0.10, v)
				if not hit.is_empty():
					gap = maxf(gap, -(hit["position"] as Vector3).distance_to(v))
		least = minf(least, gap)
	return least

func _touches(l: PersonLean.Plan, what: String) -> void:
	match l.way:
		PersonLean.Way.SHOULDER, PersonLean.Way.BACK:
			var follow: Array[String] = ["pelvis", "spine1", "thigh"]
			if l.way == PersonLean.Way.SHOULDER:
				follow = ["upperarm", "clavicle", "forearm"]
			var gap: float = INF
			for v: Vector3 in shape.part(&"Jumper", follow, 4):
				if l.way == PersonLean.Way.SHOULDER or v.y < l.at.y + 0.01:
					gap = minf(gap, (v - l.at).dot(l.out))
			check(absf(gap) < 0.01, "%s: she is %.1f cm off it" % [what, gap * 100.0])
	if l.way == PersonLean.Way.SHOULDER:
		return
	for k: int in 2:
		if (l.way == PersonLean.Way.ONE and k != l.side) or (l.way == PersonLean.Way.BACK and not l.hands[k]):
			continue
		var wool: float = _over(shape.part(&"Jumper", _names(SLEEVE, k), 3), l.out)
		check(wool > -0.022, "%s: her sleeve is %.1f cm into it" % [what, -wool * 100.0])
		if l.way == PersonLean.Way.FOREARMS:
			check(wool < 0.01, "%s: her forearm is %.1f cm over it" % [what, wool * 100.0])
			continue
		var hand: float = _over(shape.part(&"Skin", _names(HAND, k), 7), l.out)
		check(absf(hand) < 0.012, "%s: her hand is %.1f cm over it" % [what, hand * 100.0])
		var thumb: float = _over(shape.part(&"Skin", _names(THUMB, k), 7), l.out)
		check(thumb > -0.012, "%s: her thumb is %.1f cm into it" % [what, -thumb * 100.0])

## Every edge and upright that the bake found, in every way she would use it. In three parts, which can run side by side.
func test_every_lean_touches_1() -> void:
	await _every_lean(0)

func test_every_lean_touches_2() -> void:
	await _every_lean(1)

func test_every_lean_touches_3() -> void:
	await _every_lean(2)

func _every_lean(part: int) -> void:
	await _go("res://scenes/main.tscn")
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		(d as Door).shut()
	if probe == null:
		probe = MeshProbe.new(place)
		place.add_child(probe)
		shape = PersonShape.new(her)
	var c: Contacts = Contacts.of_house()
	var all: Array[Array] = []
	for i: int in c.rests.size():
		var r: Dictionary = c.rests[i]
		var into: float = atan2((r["out"] as Vector3).x, (r["out"] as Vector3).z)
		# Facing it, turned to one side of it or the other, and with her back to it.
		for turn: float in [0.0, 0.9 if i % 2 == 0 else -0.9, PI]:
			for l: PersonLean.Plan in her.leans.on_edge(r, into + turn, (r["at"] as Vector3).y - float(r["high"])):
				if (l.way == PersonLean.Way.ONE) == (absf(turn) == 0.9):
					all.append([l, "%s %d of %s, %.2f m high" % [r["kind"], i, String(r["model"]).get_file(), r["high"]]])
	for i: int in c.jambs.size():
		var out: Vector3 = c.jambs[i]["out"]
		for turn: float in [0.5, -0.5]:
			var l: PersonLean.Plan = her.leans.on_jamb(c.jambs[i], atan2(-out.x, -out.z) + PI * turn, (c.jambs[i]["at"] as Vector3).y)
			if l != null:
				all.append([l, "door frame %d" % i])
	all = all.slice(part, all.size(), 3)
	for one: Array in all:
		probe.feel(AABB((one[0] as PersonLean.Plan).at - Vector3.ONE * 0.4, Vector3.ONE * 0.8))
	await frames(3)
	var done: Dictionary[String, int] = {}
	var no_room: int = 0
	for one: Array in all:
		var l: PersonLean.Plan = one[0]
		var what: String = "%s on %s" % [String(PersonLean.Way.keys()[l.way]).to_lower(), one[1]]
		# From a step away, wherever there is room for one.
		var from: Vector3 = Vector3.INF
		for far: float in [0.12, 0.05, 0.20, 0.30]:
			for turn: float in [0.0, 1.0, -1.0]:
				var spot: Vector3 = l.spot + l.out.rotated(Vector3.UP, turn) * far
				if not from.is_finite() and p.can_stand_at(spot, Player.RADIUS):
					from = spot
		if from.is_finite():
			_put(from + Vector3.UP * 0.01, l.yaw)
			# Until she stands clear of what she was put against.
			await frames(26)
		if not from.is_finite() or not her.can_lean(l):
			no_room += 1
			continue
		her.set(&"_idle", 1.0)
		her.lean_on(l)
		if not await until(her.is_leaning, 170):
			check(false, "%s: she never got there" % what)
			continue
		await frames(6)
		var feet: Array[Vector3] = [her.global_transform * her.body.ball_of(0), her.global_transform * her.body.ball_of(1)]
		await frames(24)
		for k: int in 2:
			var slid: float = feet[k].distance_to(her.global_transform * her.body.ball_of(k))
			check(slid < 0.01, "%s: a foot slid %.1f cm" % [what, slid * 100.0])
		_touches(l, what)
		var key: String = PersonLean.Way.keys()[l.way]
		done[key] = done.get(key, 0) + 1
	print("   leaned: %s; no room at %d" % [done, no_room])
	for way: String in ["FOREARMS", "HANDS", "BACK", "ONE", "SHOULDER"]:
		check(done.get(way, 0) >= 2, "only %d leans by %s" % [done.get(way, 0), way.to_lower()])

## Left alone at the bar she leans on it, keeps still feet while she does, and is off again the moment you walk.
func test_leans_when_left_alone() -> void:
	await _go("res://scenes/main.tscn")
	# Somewhere along the bar with room to stand.
	var found: bool = false
	for r: Dictionary in Contacts.of_house().rests:
		if found or String(r["model"]).get_file() != "bar.glb":
			continue
		var out: Vector3 = r["out"]
		var at: Vector3 = (r["at"] as Vector3) + out * 0.45
		at.y -= float(r["high"]) - 0.02
		if p.can_stand_at(at, Player.RADIUS):
			_put(at, atan2(out.x, out.z))
			await frames(3)
			for l: PersonLean.Plan in her.leans.on_edge(r, atan2(out.x, out.z), at.y - 0.02):
				found = found or her.can_lean(l)
	check(found, "there is nowhere to lean along the bar")
	await frames(60)
	var before: float = her.distance_to_view(p.camera.global_position)
	check(await until(her.is_leaning, 60 * 90), "in 90 seconds beside the bar she never leaned on it")
	her.set(&"_next_cross", 9999.0)
	her.set(&"_lean_until", 9999.0)
	await frames(60)
	var feet: Array[Vector3] = [her.gait.feet[0].ball, her.gait.feet[1].ball]
	var moved: float = 0.0
	var view: float = INF
	for i: int in 240:
		await get_tree().physics_frame
		for k: int in 2:
			moved = maxf(moved, feet[k].distance_to(her.global_transform * her.body.ball_of(k) - Vector3.UP * her.body.ball_height))
		view = minf(view, her.distance_to_view(p.camera.global_position))
	check(moved < 0.01, "a foot moved %.1f cm while she leaned" % (moved * 100.0))
	check(view > minf(before - 0.1, 0.8), "the view came in from %.2f to %.2f m from her" % [before, view])
	InputRouter.sim_move = Vector2(0, -1)
	await frames(24)
	check(float(her.get(&"_lean_in")) < 0.02, "she was still leaning 0.4 seconds after setting off")
	InputRouter.sim_move = Vector2(1, 0)
	await frames(80)
	check((her.get(&"_aside") as Vector3).length() < 0.03, "she walks %.0f cm from where you steer" % ((her.get(&"_aside") as Vector3).length() * 100.0))

## Never through her own eyes, where it would only move the view.
func test_no_leaning_in_first_person() -> void:
	await _go("res://scenes/main.tscn")
	var was: float = Settings.camera_distance
	Settings.camera_distance = 0.0
	_put(Vector3(-2.36, 0.62, -5.6), PI * 0.5)
	var leaned: bool = await until(func() -> bool: return her.get(&"_lean") != null, 60 * 45)
	Settings.camera_distance = was
	check(not leaned, "she leaned on something in the first-person view")

## Beside a lit fire she warms her hands, even with something there to lean on.
func test_warms_sooner_than_leans() -> void:
	await _go("res://scenes/main.tscn")
	var found: bool = false
	for r: Dictionary in Contacts.of_house().rests:
		var out: Vector3 = r["out"]
		var at: Vector3 = (r["at"] as Vector3) + out * 0.45
		at.y -= float(r["high"]) - 0.02
		if found or not p.can_stand_at(at, Player.RADIUS):
			continue
		_put(at, atan2(out.x, out.z))
		await frames(2)
		found = her.call(&"near_fire", 2.2) != null and her.call(&"_somewhere_to_lean") != null
	check(found, "there is nothing to lean on near a fire")
	check(not await until(func() -> bool: return her.get(&"_lean") != null, 60 * 40), "she leaned instead of warming her hands")

## Along the way she was going: how far her hips are past the middle of her feet.
func _past(way: Vector3) -> float:
	var hips: Vector3 = her.global_transform * her.body.at(&"pelvis")
	var feet: Vector3 = (her.gait.feet[0].ball + her.gait.feet[1].ball) * 0.5
	return (hips - feet).dot(way)

func test_stops_with_weight() -> void:
	await _go("res://tests/test_course.tscn")
	for run: bool in [false, true]:
		var what: String = "running" if run else "walking"
		_put(Vector3(-2, 0.05, 14), 0.0)
		await frames(30)
		InputRouter.sim_move = Vector2(0, 1)
		InputRouter.sim_run = run
		await frames(80)
		InputRouter.clear_simulation()
		# Her own movement: what the spring does with it, and then where that leaves her.
		var most: float = 0.0
		var back: float = 0.0
		var late: float = 0.0
		for i: int in 150:
			await get_tree().physics_frame
			var over: float = her.weight.hips().dot(Vector3.FORWARD)
			most = maxf(most, over)
			if most > 0.01:
				back = minf(back, over)
			if i > 100:
				late = maxf(late, absf(over))
		check(most > (0.03 if run else 0.012) and most < 0.06, "%s: stopping carries her hips %.1f cm on" % [what, most * 100.0])
		check(back < -0.002 and back > -0.03, "%s: they come back %.1f cm too far" % [what, -back * 100.0])
		check(late < 0.003, "%s: they are still swinging %.1f cm" % [what, late * 100.0])
		check(absf(_past(Vector3.FORWARD)) < 0.16, "%s: she ends up %.0f cm off her feet" % [what, _past(Vector3.FORWARD) * 100.0])

func test_turns_with_weight() -> void:
	await _go("res://tests/test_course.tscn")
	_put(Vector3(-2, 0.05, 14), 0.0)
	await frames(30)
	InputRouter.sim_move = Vector2(0, 1)
	await frames(60)
	InputRouter.sim_move = Vector2(-1, 0)
	var on: float = 0.0
	var back: float = 0.0
	for i: int in 120:
		await get_tree().physics_frame
		on = maxf(on, her.weight.shoulders())
		if on > 0.02:
			back = minf(back, her.weight.shoulders())
	check(on > deg_to_rad(2.5) and on < deg_to_rad(12.0), "a sharp turn swings her shoulders %.1f degrees on" % rad_to_deg(on))
	check(back < 0.0 and back > -on, "they come back %.1f degrees too far" % rad_to_deg(-back))

func test_sits_and_rises_with_weight() -> void:
	await _go("res://scenes/main.tscn")
	var tried: Array[int] = [0, 0]
	for n: Node in place.find_children("*", "Seat", true, false):
		var seat: Seat = n as Seat
		var it: Dictionary = her.seats.find(seat.eye_position())
		var soft: int = 1 if it.get("soft", false) else 0
		if tried[soft] >= 3 or is_finite(float(it["heights"][-1])) and seat.get_parent().name == &"Pool":
			continue
		tried[soft] += 1
		var what: String = "%s/%s" % [seat.get_parent().name, seat.name]
		var way: Vector3 = Basis(Vector3.UP, seat.facing_yaw()) * Vector3.FORWARD
		if p.state_name() == &"Seated":
			p.change_state(&"Walking")
		p.reset_to_spawn()
		p.teleport(seat.eye_position() + way * 0.7 + Vector3.DOWN * 0.9, seat.facing_yaw())
		await frames(45)
		p.sit(seat)
		if not await until(func() -> bool: return int(her.get(&"_sit")) == Person.Sit.LOWERING, 400):
			check(false, "%s: she never sat down" % what)
			continue
		var low: float = INF
		for i: int in 75:
			await get_tree().physics_frame
			low = minf(low, her.body.at(&"pelvis").y)
			her.set(&"_next_seat_habit", 9999.0)
		await frames(90)
		var rest: float = her.body.at(&"pelvis").y
		if soft == 1:
			check(rest - low > 0.010 and rest - low < 0.045, "%s: she sinks %.1f cm into it and comes up again" % [what, (rest - low) * 100.0])
		else:
			check(rest - low < 0.006, "%s: she goes %.1f cm into a hard seat" % [what, (rest - low) * 100.0])
		await get_up()
		var up: bool = await until(func() -> bool: return her.mode == Person.Mode.GROUND, 200)
		check(up, "%s: she never got up" % what)
		var most: float = 0.0
		for i: int in 60:
			await get_tree().physics_frame
			most = maxf(most, her.weight.hips().dot(way))
		check(most > 0.010 and most < 0.05, "%s: getting up carries her %.1f cm on" % [what, most * 100.0])
	check(tried[0] == 3 and tried[1] == 3, "only tried %s seats, hard and soft" % str(tried))
