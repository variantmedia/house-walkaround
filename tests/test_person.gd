extends TestCase
## The person herself: feet that stay where they are put, hands that arrive, seats that fit, and what she does alone.

var place: Node3D
var p: Player
var her: Person
## How far the stick is pushed to walk her: all the way is a jog.
const WALK: float = 1.6 / 3.0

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
	for how: Array in [["walking", WALK, 0.5, 0.95], ["jogging", 1.0, 0.85, 1.3], ["running", 1.0, 1.1, 1.6]]:
		var run: bool = how[0] == "running"
		await _course(Vector3(-2, 0.05, 14))
		InputRouter.sim_move = Vector2(0, how[1])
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
		check(worst < 0.022, "%s: a planted foot slid %.1f cm in a frame" % [how[0], worst * 100.0])
		check(stride > how[2] and stride < how[3], "%s: steps of %.2f m" % [how[0], stride])

## How far a knee (or an elbow) is from straight, in degrees.
func _knee(k: int) -> float:
	var hip: Vector3 = her.body.at(&"thigh_l" if k == 0 else &"thigh_r")
	return rad_to_deg((her.body.knee_of(k) - hip).angle_to(her.body.ankle_of(k) - her.body.knee_of(k)))

func _elbow(k: int) -> float:
	var shoulder: Vector3 = her.body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
	var elbow: Vector3 = her.body.at(&"forearm_l" if k == 0 else &"forearm_r")
	return rad_to_deg((elbow - shoulder).angle_to(her.body.hand_of(k) - elbow))

func test_stands_at_ease() -> void:
	await _course(Vector3(-2, 0.05, 14))
	await frames(150)
	for side: float in [1.0, -1.0]:
		her.set(&"_next_habit", 9999.0)
		her.set(&"_next_shift", 9999.0)
		her.set(&"_arms_next", 0)
		her.set(&"_weight_goal", side * 0.9)
		her.call(&"_settle_feet", side)
		await frames(200)
		var on: int = 0 if side > 0.0 else 1
		var b: PersonBody = her.body
		check(_knee(on) < 12.0, "the leg she stands on is bent %.0f degrees" % _knee(on))
		check(_knee(1 - on) > 12.0 and _knee(1 - on) < 40.0, "the leg at rest is bent %.0f degrees" % _knee(1 - on))
		var over: float = absf(b.at(&"pelvis").x - b.ankle_of(on).x)
		check(over < absf(b.at(&"pelvis").x - b.ankle_of(1 - on).x) * 0.75, "her hips are %.0f cm from the foot that carries her" % (over * 100.0))
		check((b.at(&"thigh_l").y - b.at(&"thigh_r").y) * side > 0.008, "her hips are level")
		check((b.at(&"upperarm_l").y - b.at(&"upperarm_r").y) * side < 0.004, "her shoulders tip the same way as her hips")
		for k: int in 2:
			check(_elbow(k) < 38.0, "a hanging arm is bent %.0f degrees" % _elbow(k))
			check(absf(b.hand_of(k).x - b.at(&"pelvis").x) < 0.27, "a hand hangs %.0f cm out" % (absf(b.hand_of(k).x - b.at(&"pelvis").x) * 100.0))
			check(b.curl[k] > 0.3 and b.curl[k] < 0.7, "a resting hand is curled %.2f" % b.curl[k])
	# Left alone she does not freeze: her weight goes over from leg to leg.
	her.set(&"_next_shift", 0.0)
	var over_: int = 0
	var was: float = signf(her.gait.weight)
	for i: int in 60 * 45:
		await get_tree().physics_frame
		if absf(her.gait.weight) > 0.4 and signf(her.gait.weight) != was:
			was = signf(her.gait.weight)
			over_ += 1
	check(over_ >= 2 and over_ <= 9, "in 45 seconds she shifted her weight %d times" % over_)

func test_walks_tall() -> void:
	for push: float in [0.32, WALK]:
		await _course(Vector3(-2, 0.05, 14))
		InputRouter.sim_move = Vector2(0, push)
		await frames(70)
		var straightest: PackedFloat32Array = [90.0, 90.0]
		for i: int in 110:
			await get_tree().physics_frame
			for k: int in 2:
				if her.gait.feet[k].planted:
					straightest[k] = minf(straightest[k], _knee(k))
		check(maxf(straightest[0], straightest[1]) < 16.0, "at %.1f the leg that carries her never gets straighter than %.0f degrees" % [push, maxf(straightest[0], straightest[1])])

## A walk is a quiet thing: her hips keep level, more or less, and her ponytail hangs down her back.
func test_walks_quietly() -> void:
	await _course(Vector3(-2, 0.05, 14))
	InputRouter.sim_move = Vector2(0, WALK)
	await frames(90)
	var low: Vector3 = Vector3.INF
	var high: Vector3 = -Vector3.INF
	var hand: Vector2 = Vector2(INF, -INF)
	var tail: float = 0.0
	for i: int in 150:
		await get_tree().process_frame
		var tilt: Vector3 = Basis(her.body.way(&"pelvis")).get_euler()
		var at: Vector3 = Vector3(tilt.y, tilt.z, her.body.pos[0].y)
		low = low.min(at)
		high = high.max(at)
		var z: float = her.body.hand_of(0).z
		hand = Vector2(minf(hand.x, z), maxf(hand.y, z))
		var points: PackedVector3Array = her.hair.get(&"_at")
		tail += (points[-1] - points[0]).angle_to(Vector3.DOWN) / 150.0
	var by: Vector3 = high - low
	check(by.z < 0.045, "her hips bob by %.1f cm" % (by.z * 100.0))
	check(rad_to_deg(by.x) < 9.0 and rad_to_deg(by.y) < 9.0, "her hips twist %.0f and roll %.0f degrees" % [rad_to_deg(by.x), rad_to_deg(by.y)])
	check(hand.y - hand.x > 0.10 and hand.y - hand.x < 0.27, "her hand swings %.0f cm" % ((hand.y - hand.x) * 100.0))
	check(rad_to_deg(tail) < 33.0, "her ponytail streams out at %.0f degrees" % rad_to_deg(tail))

## A jog is not a hurried walk: both feet leave the ground, her knees come up, her elbows are bent and swing, she leans
## into it, takes quick steps, and it costs her a little breath. Running she does more of all of it.
func test_jogs() -> void:
	var leans: PackedFloat32Array = PackedFloat32Array()
	var breath: PackedFloat32Array = PackedFloat32Array()
	for run: bool in [false, true]:
		var how: String = "running" if run else "jogging"
		await _course(Vector3(-2, 0.05, 14))
		her.exertion = 0.0
		InputRouter.sim_move = Vector2(0, 1)
		InputRouter.sim_run = run
		await frames(80)
		var up: int = 0
		var knee: float = 0.0
		var elbow: Vector2 = Vector2(INF, -INF)
		var hand: Vector2 = Vector2(INF, -INF)
		var hips: Vector2 = Vector2(INF, -INF)
		var lean: float = 0.0
		var tail: float = 0.0
		var steps: Array[int] = [0]
		var count: Callable = func(_w: Vector3, _l: bool, _s: float) -> void: steps[0] += 1
		her.foot_down.connect(count)
		for i: int in 120:
			await get_tree().process_frame
			var b: PersonBody = her.body
			up += 1 if not her.gait.feet[0].planted and not her.gait.feet[1].planted else 0
			knee = maxf(knee, _knee(0))
			elbow = Vector2(minf(elbow.x, _elbow(0)), maxf(elbow.y, _elbow(0)))
			hand = Vector2(minf(hand.x, b.hand_of(0).z), maxf(hand.y, b.hand_of(0).z))
			hips = Vector2(minf(hips.x, b.pos[0].y), maxf(hips.y, b.pos[0].y))
			var back: Vector3 = b.at(&"neck") - b.pos[0]
			lean += rad_to_deg(atan2(back.z, back.y)) / 120.0
			var points: PackedVector3Array = her.hair.get(&"_at")
			tail += rad_to_deg((points[-1] - points[0]).angle_to(Vector3.DOWN)) / 120.0
		her.foot_down.disconnect(count)
		leans.append(lean)
		breath.append(her.exertion)
		check(up > 20 and up < 75, "%s: off the ground for %d frames of 120" % [how, up])
		check(steps[0] >= 5 and steps[0] <= 7, "%s: %d steps in two seconds" % [how, steps[0]])
		check(knee > 80.0 and knee < 125.0, "%s: her knee bends %.0f degrees" % [how, knee])
		check(elbow.x > 55.0 and elbow.y < 125.0 and elbow.y - elbow.x > 15.0, "%s: her elbow is bent %.0f to %.0f degrees" % [how, elbow.x, elbow.y])
		check(hand.y - hand.x > 0.16 and hand.y - hand.x < 0.45, "%s: her hand swings %.0f cm" % [how, (hand.y - hand.x) * 100.0])
		check(hips.y - hips.x > 0.025 and hips.y - hips.x < 0.10, "%s: her hips rise and fall %.1f cm" % [how, (hips.y - hips.x) * 100.0])
		check(tail > 22.0 and tail < 55.0, "%s: her ponytail is out at %.0f degrees" % [how, tail])
	check(leans[0] > 5.0 and leans[0] < 13.0 and leans[1] > leans[0] + 1.5, "she leans %.0f degrees at a jog and %.0f at a run" % [leans[0], leans[1]])
	check(breath[0] > 0.15 and breath[0] < 0.55 and breath[1] > breath[0], "a jog costs her %.2f and a run %.2f" % [breath[0], breath[1]])

func test_feet_find_the_stairs() -> void:
	await _course(Vector3(-6, 0.05, -2.5))
	InputRouter.sim_move = Vector2(0, 1)
	var deepest: float = 0.0
	var took: int = 0
	var began: int = 0
	for i: int in 480:
		await get_tree().physics_frame
		took = i
		if p.global_position.z > -4.0:
			began = i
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
	var pace: float = 3.4 / maxf((took - began) / 60.0, 0.01)
	check(pace > 0.55 and pace < 1.5, "she climbs at %.1f m a second" % pace)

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
	var moved_at: Vector2 = await _when_it_moves(func() -> bool: return door.is_open)
	check(door.is_open, "the door is still shut")
	check(absf(moved_at.x) < 0.01, "the door moved with her hand %.1f cm off the knob" % (moved_at.x * 100.0))
	check(moved_at.y < 0.006, "a finger was %.1f cm inside the knob" % (moved_at.y * 100.0))
	await frames(50)
	check(p.global_position.distance_to(hold.call()) > 0.3, "the door ran into her")

## How her hand lies on what she uses, as _touching has it, at the moment that it answers. Both are 9 if she never took hold.
func _when_it_moves(moved: Callable) -> Vector2:
	var last: Vector2 = Vector2(9.0, 9.0)
	for i: int in 240:
		await get_tree().physics_frame
		var g: Dictionary = her.get(&"_gesture")
		if moved.call():
			break
		if not g.is_empty() and not (g["thing"] as Dictionary).is_empty():
			var hold: Dictionary = g["thing"]
			var axis: Vector3 = ((hold["node"] as Node3D).global_basis * (hold["along"] as Vector3)).normalized()
			last = _touching(int(g["hand"]), Contacts.middle_of(hold), axis, hold["size"], hold["kind"])
	return last

## The way the player does it, by looking at a lamp and pressing the button.
func test_switches_lamps_by_the_pull() -> void:
	await _house(Vector3(0, 0.05, 1.0))
	for spot: Array in [["Cottage/Lamp", Vector3(-2.1, 0.65, -4.1), PI * 0.5], ["Cottage/Lamp3", Vector3(-1.5, 0.65, -4.72), -PI * 0.5]]:
		await _put(spot[1], spot[2])
		p.pitch = -0.2
		await frames(20)
		var lamp: Lamp = place.get_node(NodePath(String(spot[0]))).find_children("*", "Lamp", true, false)[0] as Lamp
		var was: bool = lamp.lit
		InputRouter.press_interact()
		var at: Vector2 = await _when_it_moves(func() -> bool: return lamp.lit != was)
		check(lamp.lit != was, "%s: it was never switched" % spot[0])
		check(absf(at.x) < 0.01, "%s: it went out with her fingers %.1f cm off the pull" % [spot[0], at.x * 100.0])
		check(at.y < 0.006, "%s: a finger was %.1f cm inside the pull" % [spot[0], at.y * 100.0])
		await frames(70)

## Where a joint of the skeleton is as it is drawn, not as her code means it to be.
func _joint(k: int, bone: String) -> Transform3D:
	var b: int = her.body.skeleton.find_bone(bone + ("_l" if k == 0 else "_r"))
	return her.body.skeleton.global_transform * her.body.skeleton.get_bone_global_pose(b)

## How far her skin is from the surface of what she holds, in metres: the palm, or for a pinch the nearer of finger and thumb,
## then the deepest any finger goes in.
func _touching(k: int, middle: Vector3, axis: Vector3, size: float, kind: StringName) -> Vector2:
	var hand: Transform3D = _joint(k, "hand")
	var off: Callable = func(at: Vector3, bone: float) -> float:
		var to: Vector3 = at - middle
		if kind != &"knob" and kind != &"pull":
			to -= axis * to.dot(axis)
		return to.length() - size * 0.5 - bone
	var palm: float = off.call(hand * (her.body.reach_way(k) * 0.072), PersonGrip.PALM)
	var deepest: float = 0.0
	var tips: PackedFloat32Array = PackedFloat32Array()
	for f: int in 5:
		var name_: String = "thumb" if f == 4 else String(PersonBody.FINGERS[f])
		var a: Vector3 = _joint(k, name_ + "2").origin
		var b: Transform3D = _joint(k, name_ + "3")
		var rest_way: Vector3 = (her.body.rest[her.body.id[StringName(name_ + "3" + ("_l" if k == 0 else "_r"))]] - her.body.rest[her.body.id[StringName(name_ + "2" + ("_l" if k == 0 else "_r"))]]).normalized()
		var tip: Vector3 = b * (rest_way * PersonGrip.TIP[f])
		var pad: float = PersonGrip.THUMB_PAD if f == 4 else PersonGrip.PAD[2]
		var near: float = INF
		for j: int in 9:
			near = minf(near, off.call(a.lerp(b.origin, j / 8.0), PersonGrip.PAD[1]))
			near = minf(near, off.call(b.origin.lerp(tip, j / 8.0), pad))
		tips.append(near)
		if kind != &"pull" or f == 0 or f == 4:
			deepest = maxf(deepest, -near)
	return Vector2(palm if kind != &"pull" else maxf(tips[0], tips[4]), deepest)

## Every knob, pull, bar, cup and glass in the house, wherever she can stand to reach it: does her hand really close on it?
func test_every_grip_fits() -> void:
	await _house(Vector3(0, 0.05, 1.0))
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		(d as Door).shut()
	await frames(2)
	var c: Contacts = Contacts.of_house()
	var tried: Dictionary[StringName, int] = {}
	var out_of_reach: int = 0
	for h: Dictionary in c.holds:
		var hold: Dictionary = h.duplicate()
		var n: Node3D = place.get_node(NodePath(String(h["owner"]))) as Node3D
		hold["node"] = n
		var middle: Vector3 = Contacts.middle_of(hold)
		var out: Vector3 = ((n.global_basis * (h["out"] as Vector3)) * Vector3(1.0, 0.0, 1.0)).normalized()
		# In front of it if there is room, else wherever there is.
		var spot: Vector3 = Vector3.INF
		for far: float in [0.50, 0.42, 0.58, 0.68, 0.80]:
			for turn: int in 12:
				@warning_ignore("integer_division")
				var way: Vector3 = out.rotated(Vector3.UP, (turn + 1) / 2 * (0.35 if turn % 2 == 0 else -0.35))
				if h["kind"] == &"knob" and way.dot(out) < 0.8:
					continue
				for low: float in [0.90, 1.05, 1.20, 0.75, 1.35]:
					var at: Vector3 = middle + way * far + Vector3.DOWN * low
					var floor_: Dictionary = p._raycast(at + Vector3.UP * 0.3, at + Vector3.DOWN * 0.3)
					if spot == Vector3.INF and not floor_.is_empty() and p.can_stand_at((floor_["position"] as Vector3) + Vector3.UP * 0.02):
						spot = (floor_["position"] as Vector3) + Vector3.UP * 0.02
		if not spot.is_finite():
			out_of_reach += 1
			continue
		var to: Vector3 = middle - spot
		InputRouter.clear_simulation()
		p.teleport(spot, atan2(-to.x, -to.z))
		await frames(12)
		her.reach(func() -> Vector3: return Contacts.middle_of(hold), &"door" if h["kind"] == &"knob" else &"switch", 0.4, hold)
		var gap: float = INF
		var deep: float = INF
		for i: int in 62:
			await get_tree().physics_frame
			var g: Dictionary = her.get(&"_gesture")
			if g.is_empty() or float(g["time"]) < float(g["before"]) + 0.16 or float(g["time"]) > float(g["before"]) + 0.38:
				continue
			var found: Vector2 = _touching(int(g["hand"]), Contacts.middle_of(hold), (n.global_basis * (h["along"] as Vector3)).normalized(), h["size"], h["kind"])
			if absf(found.x) < gap:
				gap = absf(found.x)
				deep = found.y
		tried[h["kind"]] = tried.get(h["kind"], 0) + 1
		check(gap < 0.01, "%s of %s: her hand is %.1f cm off it" % [h["kind"], h["owner"], gap * 100.0])
		check(deep < 0.006, "%s of %s: a finger is %.1f cm inside it" % [h["kind"], h["owner"], deep * 100.0])
	print("   held: %s; no room to stand by %d" % [tried, out_of_reach])
	check(tried.get(&"knob", 0) >= 3 and tried.get(&"pull", 0) >= 8, "only tried %s" % tried)

## Up and down both kinds of stairs: once her hand is on the rail it stays there to the end.
func test_holds_the_stair_rail() -> void:
	await _house(Vector3(0, 0.05, 1.0))
	var c: Contacts = Contacts.of_house()
	for f: Array in [["the cottage stairs", Vector3(-3.45, 0.65, -6.15), Vector3(-3.45, 3.55, -1.9)], ["the annex stairs", Vector3(4.9, 0.1, -9.38), Vector3(10.1, 3.05, -9.38)]]:
		for down: bool in [false, true]:
			var from: Vector3 = f[2] if down else f[1]
			var to: Vector3 = f[1] if down else f[2]
			var way: Vector3 = ((to - from) * Vector3(1.0, 0.0, 1.0)).normalized()
			var what: String = "%s %s" % ["down" if down else "up", f[0]]
			await _put(from, atan2(-way.x, -way.z))
			var worst: float = 0.0
			var deepest: float = 0.0
			var hips: float = 9.0
			var at_hips: Vector3 = Vector3.ZERO
			var held: int = 0
			var let_go: int = 0
			var stillest: float = 9.0
			var unseen: int = 0
			var was: Vector3 = Vector3.INF
			for i: int in 700:
				InputRouter.sim_move = Vector2(0, 0.7)
				await get_tree().physics_frame
				if (to - p.global_position).dot(way) < 0.1:
					break
				var r: int = her.get(&"_rail")
				var on: bool = r >= 0 and float(her.get(&"_rail_in")) >= 1.0
				if on:
					held += 1
					unseen += 1 if her.ghost > 0.5 else 0
					var points: PackedVector3Array = c.rails[r]["points"]
					var k: int = her.get(&"_rail_hand")
					var axis: Vector3 = (points[-1] - points[0]).normalized()
					var size: float = c.rails[r]["size"]
					var middle: Vector3 = points[0] - (c.rails[r]["out"] as Vector3) * size * 0.5
					var t: Vector2 = _touching(k, middle, axis, size, &"rail")
					worst = maxf(worst, absf(t.x))
					deepest = maxf(deepest, t.y)
					var at: Vector3 = _joint(k, "hand").origin
					if was.is_finite():
						stillest = minf(stillest, was.distance_to(at) * 60.0)
					was = at
				elif held > 0:
					# The end of the rail is the only reason to.
					var along: float = (p.global_position - from).dot(way)
					let_go += 1 if along < from.distance_to(Vector3(to.x, from.y, to.z)) - 1.3 else 0
				if her.gait.stair > 0.95:
					if her.body.at(&"pelvis").y < hips:
						hips = her.body.at(&"pelvis").y
						at_hips = p.global_position
			InputRouter.clear_simulation()
			check(held > 150, "%s: her hand was on the rail for only %d frames" % [what, held])
			check(let_go == 0, "%s: she let go of the rail for %d frames" % [what, let_go])
			check(unseen < held * 0.15, "%s: the view is too close to see her for %d of %d frames" % [what, unseen, held])
			check(worst < 0.01, "%s: her palm came %.1f cm off the rail" % [what, worst * 100.0])
			check(deepest < 0.008, "%s: a finger went %.1f cm into the rail" % [what, deepest * 100.0])
			check(stillest < 0.12, "%s: her hand never holds still on the rail, %.2f m a second at best" % [what, stillest])
			check(hips > 0.66, "%s: her hips sink to %.2f m at %s" % [what, hips, at_hips.snappedf(0.01)])

## She sees stairs coming, gathers her feet and takes them one at a time, without sinking at the first or the last.
func test_jogs_up_and_down_stairs() -> void:
	await _house(Vector3(0, 0.05, 1.0))
	for f: Array in [["the cottage stairs", Vector3(-3.45, 0.65, -6.4), Vector3(-3.45, 3.55, -1.9)], ["the annex stairs", Vector3(4.9, 0.1, -9.38), Vector3(10.6, 3.05, -9.38)]]:
		for down: bool in [false, true]:
			for run: bool in [false, true]:
				var from: Vector3 = f[2] if down else f[1]
				var to: Vector3 = f[1] if down else f[2]
				var way: Vector3 = ((to - from) * Vector3(1.0, 0.0, 1.0)).normalized()
				var what: String = "%s %s %s" % ["running" if run else "jogging", "down" if down else "up", f[0]]
				await _put(from, atan2(-way.x, -way.z))
				var hips: float = 9.0
				var frames_: int = 0
				var steps: Array[int] = [0]
				var count: Callable = func(_w: Vector3, _l: bool, _s: float) -> void: steps[0] += 1 if her.gait.stair > 0.95 else 0
				her.foot_down.connect(count)
				InputRouter.sim_move = Vector2(0, 1)
				InputRouter.sim_run = run
				for i: int in 460:
					await get_tree().physics_frame
					if her.gait.stair > 0.95:
						frames_ += 1
						hips = minf(hips, her.body.at(&"pelvis").y)
					if (to - p.global_position).dot(way) < 0.1:
						break
				her.foot_down.disconnect(count)
				InputRouter.clear_simulation()
				var rate: float = steps[0] * 60.0 / maxf(frames_, 1.0)
				check((to - p.global_position).dot(way) < 0.2, "%s: she only got to %s" % [what, p.global_position.snappedf(0.01)])
				check(hips > 0.61, "%s: her hips sink to %.2f m" % [what, hips])
				check(rate > 3.4 and rate < 6.8, "%s: %.1f steps a second" % [what, rate])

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
			# She starts in the middle of the hot tub here: wait for the view.
			if since > 45 or (int(her.get(&"_sit")) > 0 and not what.begins_with("Pool")):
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
		await get_up()
		if not await until(func() -> bool: return p.state_name() != &"Seated" and her.mode != Person.Mode.SEAT and her.mode != Person.Mode.ACT, 420):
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

## Everything the bake wrote down is on something real, and nothing she should be able to touch was left out.
func test_everything_has_somewhere_to_hold() -> void:
	await _house(Vector3(0, 0.05, 1.0))
	var c: Contacts = load("res://models/person/contacts.res") as Contacts
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		(d as Door).shut()
	var probe: MeshProbe = MeshProbe.new(place)
	place.add_child(probe)
	var spots: Array[Array] = []
	for r: Dictionary in c.rails:
		for q: Vector3 in r["points"]:
			spots.append(["rail", q, r["out"]])
	for r: Dictionary in c.rests:
		# An edge has nothing under half of it: ask just inside.
		spots.append(["%s of %s" % [r["kind"], r["model"]], (r["at"] as Vector3) - (r["out"] as Vector3) * (0.0 if r["kind"] == &"back" else 0.012), Vector3.UP])
	for r: Dictionary in c.jambs:
		spots.append(["door frame", (r["at"] as Vector3) + Vector3.UP * 1.26, r["out"]])
	for h: Dictionary in c.holds:
		var n: Node3D = place.get_node_or_null(NodePath(String(h["owner"]))) as Node3D
		if n == null:
			check(false, "a %s belongs to %s, which is not there" % [h["kind"], h["owner"]])
			continue
		spots.append(["%s of %s" % [h["kind"], h["owner"]], n.global_transform * (h["at"] as Vector3), (n.global_basis * (h["out"] as Vector3)).normalized()])
	for s: Array in spots:
		probe.feel(AABB((s[1] as Vector3) - Vector3.ONE * 0.05, Vector3.ONE * 0.1))
	for n: Node in place.find_children("*", "Seat", true, false):
		probe.feel(AABB((n as Node3D).global_position - Vector3(1.3, 1.7, 1.3), Vector3(2.6, 2.6, 2.6)))
	await frames(3)
	var off: int = 0
	var first: String = ""
	for s: Array in spots:
		var hit: Dictionary = probe.snap(s[1], s[2], 0.018)
		if hit.is_empty() or (hit["position"] as Vector3).distance_to(s[1]) > 0.01:
			off += 1
			if first == "":
				first = "%s at %s" % [s[0], (s[1] as Vector3).snappedf(0.01)]
	check(off == 0, "%d of %d contacts have no surface within 1 cm, first the %s" % [off, spots.size(), first])
	# Every rail, latch and switch.
	var wanted: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/pipeline/build_touches.json"))
	var rails: int = 0
	for n: Node in place.find_children("*", "Node3D", true, false):
		rails += (wanted.get(n.scene_file_path, []) as Array).filter(func(t: Dictionary) -> bool: return t["kind"] == "rail").size()
	check(rails > 10 and c.rails.size() == rails, "%d handrails, but contacts for %d" % [rails, c.rails.size()])
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		check(c.holds_of(d, place).size() == 2, "%s has %d knobs" % [d.name, c.holds_of(d, place).size()])
	var lamps: Array[Node] = place.find_children("*", "Lamp", true, false)
	check(lamps.size() >= 9, "only %d lamps" % lamps.size())
	for l: Node in lamps:
		var pulls: int = c.holds.filter(func(h: Dictionary) -> bool: return h["kind"] == &"pull" and (place.get_node(NodePath(String(h["owner"]))) as Node3D).global_position.distance_to((l as Node3D).global_position) < 1.8).size()
		check(pulls > 0, "%s has no switch" % place.get_path_to(l))
	# Every counter, and every chair back she can get behind.
	for what: String in ["bar.glb", "kitchen.glb", "console.glb", "sideboard.glb", "pool_table.glb"]:
		check(c.rests.any(func(r: Dictionary) -> bool: return String(r["model"]).get_file() == what), "nowhere to lean on %s" % what)
	var backs: int = 0
	for n: Node in place.find_children("*", "Seat", true, false):
		var s: Seat = n as Seat
		var way: Vector3 = Basis(Vector3.UP, s.facing_yaw()) * Vector3.FORWARD
		var ridge: Vector3 = probe.ridge(s.eye_position(), way)
		# A bean bag has no back to speak of.
		if not ridge.is_finite() or "beanbag" in probe.model_of(probe.snap(ridge, Vector3.UP, 0.03)):
			continue
		var under: Dictionary = p._raycast(ridge - way * 0.42, ridge - way * 0.42 + Vector3.DOWN * 1.35)
		if under.is_empty() or ridge.y - (under["position"] as Vector3).y < 0.7 or ridge.y - (under["position"] as Vector3).y > 1.18 or not p.can_stand_at((under["position"] as Vector3) + Vector3.UP * 0.02, 0.17):
			continue
		backs += 1
		check(not c.rests_near(ridge, 0.2).is_empty(), "%s: nothing to rest a hand on along its back" % place.get_path_to(s))
	# The dining chairs too, though two of them have no seat of their own and two stand in the corner.
	var table: Node3D = place.find_children("RoundWoodenTable01*", "Node3D", true, false)[0] as Node3D
	var chairs: int = 0
	for n: Node in place.find_children("DiningChair02*", "Node3D", true, false):
		var at: Vector3 = (n as Node3D).global_position
		var behind: Vector3 = at + (at - table.global_position).slide(Vector3.UP).normalized() * 0.72
		if n.scene_file_path == "" or not p.can_stand_at(behind + Vector3.UP * 0.02, 0.17):
			continue
		chairs += 1
		check(c.rests.any(func(r: Dictionary) -> bool: return r["model"] == n.scene_file_path and (r["at"] as Vector3).distance_to(at) < 1.2), "nothing to rest a hand on along %s" % place.get_path_to(n))
	check(chairs > 0, "no dining chair she can get behind")
	check(backs >= 8, "only %d chair backs she can get behind" % backs)
	probe.queue_free()
