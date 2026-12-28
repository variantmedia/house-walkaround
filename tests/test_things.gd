extends TestCase
## That she can pick up what stands beside her seat, use it and put it back, and that at no moment does it jump, leave
## her hand, or end up anywhere but where it was.

const HAND: Array[String] = ["hand_", "index1_", "index2_", "index3_", "middle1_", "middle2_", "middle3_", "ring1_", "ring2_", "ring3_", "little1_", "little2_", "little3_", "thumb1_", "thumb2_", "thumb3_"]

var place: Node3D
var p: Player
var her: Person
var things: PersonThings
var shape: PersonShape
var probe: MeshProbe

func before_each() -> void:
	if place == null:
		place = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		get_tree().root.add_child.call_deferred(place)
		await frames(4)
		p = place.get_node(^"Player") as Player
		her = p.person
		things = her.things
		shape = PersonShape.new(her)
	InputRouter.clear_simulation()

func _sit(seat: Seat) -> bool:
	var way: Vector3 = Basis(Vector3.UP, seat.facing_yaw()) * Vector3.FORWARD
	p.reset_to_spawn()
	p.teleport(seat.eye_position() + way * 0.7 + Vector3.DOWN * 0.9, seat.facing_yaw())
	await frames(20)
	p.sit(seat)
	return await until(func() -> bool: return her.is_sat(), 560)

func _seats(with_thing: bool) -> Array[Node]:
	return place.find_children("*", "Seat", true, false).filter(func(s: Node) -> bool: return (Things.current.at_seat((s as Seat).eye_position()) != null) == with_thing)

func _name(seat: Seat) -> String:
	return "%s/%s" % [seat.get_parent().name, seat.name]

## From her skin to what she holds: the nearest of her hand, below 0 if it is in it.
func _gap(t: Thing, k: int) -> float:
	var names: Array[String] = []
	for n: String in HAND:
		names.append(n + "lr"[k])
	var into: Transform3D = t.global_transform.affine_inverse()
	var least: float = INF
	for v: Vector3 in shape.part(&"Skin", names, 3):
		var q: Vector3 = into * v
		if t.is_cup():
			# Where it is as thick as the hand was told.
			if absf(q.y - float(t.facts["grip"])) < 0.012:
				least = minf(least, Vector2(q.x, q.z).length() - float(t.facts["size"]) * 0.5)
		else:
			var half: Vector3 = Vector3(float(t.facts["d"]) * 0.5, t.height() * (0.25 if t.open > 0.5 else 0.5), float(t.facts["h"]) * 0.5)
			var off: Vector3 = (q - Vector3(-half.x, half.y, 0.0)).abs() - half
			least = minf(least, off.max(Vector3.ZERO).length() + minf(maxf(off.x, maxf(off.y, off.z)), 0.0))
	return least

## Watches a thing for a while. step: how far it goes in a frame; jerk: how much that changes from one frame to the next.
func _watch(t: Thing, seen: Dictionary, done: Callable, most: int) -> bool:
	for i: int in most:
		if done.call():
			return true
		await get_tree().physics_frame
		var at: Transform3D = t.global_transform
		if seen.has("at"):
			var step: Vector3 = at.origin - (seen["at"] as Transform3D).origin
			seen["step"] = maxf(seen.get("step", 0.0), step.length())
			seen["jerk"] = maxf(seen.get("jerk", 0.0), step.distance_to(seen.get("went", Vector3.ZERO)))
			seen["turn"] = maxf(seen.get("turn", 0.0), at.basis.get_rotation_quaternion().angle_to((seen["at"] as Transform3D).basis.get_rotation_quaternion()))
			seen["went"] = step
		seen["at"] = at
		if things.has_hold():
			var wrist: Vector3 = her.body.hand_of(things.k)
			if seen.has("wrist"):
				seen["hand"] = maxf(seen.get("hand", 0.0), wrist.distance_to(seen["wrist"]))
			seen["wrist"] = wrist
			var bent: float = her.body.wrist_bend(things.k)
			if bent > seen.get("bend", 0.0):
				seen["bend"] = bent
				seen["when"] = PersonThings.Do.keys()[things.doing]
			# Clear of the table and of what else is on it, once it is off its own spot.
			if Vector2(at.origin.x - t.home.origin.x, at.origin.z - t.home.origin.z).length() > 0.10 and (things.doing == PersonThings.Do.LIFT or things.doing == PersonThings.Do.PLACE):
				var high: float = 0.10
				var under: float = probe.under(at.origin + Vector3.UP * high, 0.4)
				if is_finite(under):
					if at.origin.y - under < seen.get("clear", INF):
						seen["clear"] = at.origin.y - under
						seen["over"] = probe.model_of(probe.ray(at.origin + Vector3.UP * high, at.origin + Vector3.DOWN * 0.3)).get_file()
			if i % 9 == 0 and things.get(&"_turn_at") < 0.0:
				var gap: float = _gap(t, things.k)
				seen["off"] = maxf(seen.get("off", -INF), gap)
				seen["in"] = minf(seen.get("in", INF), gap)
	return done.call()

func _every(part: int) -> void:
	var all: Array[Node] = _seats(true)
	check(all.size() >= 25, "only %d seats have anything beside them" % all.size())
	for i: int in range(part, all.size(), 5):
		var seat: Seat = all[i] as Seat
		var t: Thing = Things.current.at_seat(seat.eye_position())
		var what: String = "%s (%s)" % [_name(seat), t.name]
		var home: Transform3D = t.home
		if not await _sit(seat):
			check(false, "%s: she never sat down" % what)
			continue
		await frames(10)
		check(String(p.get(&"_prompt")).begins_with("Pick up"), "%s: it says '%s'" % [what, String(p.get(&"_prompt"))])
		probe = MeshProbe.new(place)
		add_child(probe)
		probe.feel(AABB(seat.eye_position() - Vector3(1.0, 1.3, 1.0), Vector3(2.0, 1.6, 2.0)))
		await frames(2)
		var seen: Dictionary = {}
		InputRouter.press_interact()
		if not await _watch(t, seen, func() -> bool: return things.doing == PersonThings.Do.HOLD, 330):
			check(false, "%s: she never had it (%s)" % [what, PersonThings.Do.keys()[things.doing]])
			continue
		check(t.global_position.distance_to(home.origin) > 0.05, "%s: it is still on the table" % what)
		if t.is_cup():
			things.set(&"_next_sip", 0.0)
			var full: float = t.level
			await _watch(t, seen, func() -> bool: return things.at_lips() >= 1.0, 200)
			await _watch(t, seen, func() -> bool: return false, 40)
			# The rim against her lips.
			var lips: Vector3 = her.frame() * (her.body.at(&"head") + her.body.way(&"head") * (PersonThings.LIPS - her.body.rest[her.body.id[&"head"]]))
			var q: Vector3 = t.global_transform.affine_inverse() * lips
			var gap: float = Vector2(Vector2(q.x, q.z).length() - float(t.facts["lip"]), q.y - float(t.facts["rim"])).length()
			check(gap < 0.012, "%s: she drinks %.1f cm away from it" % [what, gap * 100.0])
			await _watch(t, seen, func() -> bool: return not things.is_sipping(), 200)
			check(t.level < full - 0.001, "%s: she drank and it is as full as before" % what)
		else:
			check(t.open == 1.0, "%s: it is not open" % what)
			var page: int = t.page
			things.turn()
			await _watch(t, seen, func() -> bool: return things.get(&"_turn_at") < 0.0, 200)
			check(t.page == page + 2, "%s: she turned from page %d to %d" % [what, page, t.page])
		InputRouter.press_interact()
		if not await _watch(t, seen, func() -> bool: return things.doing == PersonThings.Do.NOTHING, 420):
			check(false, "%s: she never put it down (%s)" % [what, PersonThings.Do.keys()[things.doing]])
			continue
		check(t.global_transform.is_equal_approx(home.orthonormalized()), "%s: it is %.2f cm from where it stood" % [what, t.global_position.distance_to(home.origin) * 100.0])
		probe.queue_free()
		check(seen.get("clear", 1.0) > -0.004, "%s: it went %.1f cm into %s on its way" % [what, -seen.get("clear", 1.0) * 100.0, seen.get("over", "")])
		print("   %s: clear %.1f cm, step %.1f cm, change %.2f cm, turn %.2f, off %.1f mm, in %.1f mm, wrist %.2f (%s)" % [what, seen.get("clear", 1.0) * 100.0, seen["step"] * 100.0, seen["jerk"] * 100.0, seen["turn"], seen["off"] * 1000.0, seen["in"] * 1000.0, seen["bend"], seen["when"]])
		check(seen["step"] < 0.030, "%s: it went %.1f cm in one frame" % [what, seen["step"] * 100.0])
		check(seen["jerk"] < 0.004, "%s: its movement changed by %.2f cm from one frame to the next" % [what, seen["jerk"] * 100.0])
		check(seen["turn"] < 0.09, "%s: it turned %.2f in one frame" % [what, seen["turn"]])
		check(seen["hand"] < 0.035, "%s: her hand went %.1f cm in one frame" % [what, seen["hand"] * 100.0])
		check(seen["off"] < 0.010, "%s: her hand was %.1f cm away from it" % [what, seen["off"] * 100.0])
		check(seen["in"] > -0.010, "%s: her hand was %.1f cm inside it" % [what, -seen["in"] * 100.0])
		check(seen["bend"] < 1.40, "%s: her wrist was bent by %.2f" % [what, seen["bend"]])

func test_every_thing_up_and_down_1() -> void:
	await _every(0)

func test_every_thing_up_and_down_2() -> void:
	await _every(1)

func test_every_thing_up_and_down_3() -> void:
	await _every(2)

func test_every_thing_up_and_down_4() -> void:
	await _every(3)

func test_every_thing_up_and_down_5() -> void:
	await _every(4)

## Walking off with it is not possible: she puts it back first, then gets up.
func test_puts_it_back_before_getting_up() -> void:
	var seat: Seat = place.get_node(^"Cottage/Seat3") as Seat
	check(await _sit(seat), "she never sat down")
	var t: Thing = her.thing_here()
	check(t != null, "there is nothing by the fire")
	if t == null:
		return
	InputRouter.press_interact()
	await until(func() -> bool: return things.doing == PersonThings.Do.HOLD, 330)
	InputRouter.sim_move = Vector2(0, 1)
	await frames(20)
	check(p.state_name() == &"Seated", "she got up with it in her hand")
	check(await until(func() -> bool: return p.state_name() == &"Walking", 420), "she never got up")
	check(t.global_transform.is_equal_approx(t.home.orthonormalized()), "she left it %.1f cm from its place" % (t.global_position.distance_to(t.home.origin) * 100.0))
	InputRouter.clear_simulation()
	# Changing her mind on the way to it is fine too.
	check(await _sit(seat), "she never sat down again")
	InputRouter.press_interact()
	await frames(16)
	await get_up()
	check(await until(func() -> bool: return p.state_name() == &"Walking", 200), "she reached for it, thought better of it, and is stuck")
	check(t.global_position.distance_to(t.home.origin) < 0.0001, "she never took it, and it moved")

func test_e_still_gets_up_where_there_is_nothing() -> void:
	var seat: Seat = place.get_node(^"Cottage/Seat5") as Seat
	check(_seats(false).has(seat), "there is something at the armchair")
	check(await _sit(seat), "she never sat down")
	await frames(10)
	check(String(p.get(&"_prompt")) == "Stand up", "it says '%s'" % String(p.get(&"_prompt")))
	InputRouter.press_interact()
	check(await until(func() -> bool: return p.state_name() == &"Walking", 200), "she never got up")

## Taken away in the middle of it, by the menu or a fall into the pool, she does not take it along.
func test_taken_away_with_it() -> void:
	check(await _sit(place.get_node(^"Cottage/Seat") as Seat), "she never sat down")
	var t: Thing = her.thing_here()
	InputRouter.press_interact()
	await until(func() -> bool: return things.doing == PersonThings.Do.HOLD, 330)
	p.reset_to_spawn()
	await frames(5)
	check(things.doing == PersonThings.Do.NOTHING and t.global_position.distance_to(t.home.origin) < 0.0001, "it went along with her")

## Through her own eyes there is no hand to hold it, so it mustn't hang in the air by itself.
func test_nothing_floats_in_first_person() -> void:
	var seat: Seat = _seats(true)[0] as Seat
	check(await _sit(seat), "she never sat")
	await frames(60)
	var t: Thing = Things.current.at_seat(seat.eye_position())
	her.pick_up()
	check(await until(func() -> bool: return things.doing == PersonThings.Do.HOLD, 400), "she never picked it up")
	check(t.visible, "it is not drawn in the usual view")
	InputRouter.sim_close = true
	await frames(60)
	check(not t.visible, "it floats in the first-person view")
	InputRouter.sim_close = false
	await frames(60)
	check(t.visible, "it did not come back")
	things.put_down()
	await until(func() -> bool: return things.doing == PersonThings.Do.NOTHING, 600)
	check(t.visible, "it is gone from the table")
