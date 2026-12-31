extends TestCase
## That the house answers her: seats take her shape and give it up again, curtains stir as she passes, wet boots leave
## prints where they came down, and her jumper feels the garden's wind.

var place: Node3D
var p: Player
var her: Person

func _house() -> void:
	if place == null:
		place = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		get_tree().root.add_child.call_deferred(place)
		await frames(4)
		p = place.get_node(^"Player") as Player
		her = p.person
	InputRouter.clear_simulation()

func _put(at: Vector3, yaw: float) -> void:
	InputRouter.clear_simulation()
	p.teleport(at, yaw)
	her.set(&"_next_habit", 9999.0)
	her.soak = 0.0
	await frames(30)

# --- Seats ---------------------------------------------------------------------------------

func _sit(seat: Seat) -> bool:
	var way: Vector3 = Basis(Vector3.UP, seat.facing_yaw()) * Vector3.FORWARD
	p.reset_to_spawn()
	p.teleport(seat.eye_position() + way * 0.7 + Vector3.DOWN * 0.9, seat.facing_yaw())
	await frames(40)
	p.sit(seat)
	if not await until(func() -> bool: return her.is_sat(), 560):
		return false
	her.set(&"_next_seat_habit", 9999.0)
	await frames(50)
	return true

func _seats(part: int) -> void:
	await _house()
	var shape: PersonShape = PersonShape.new(her)
	var soft: Array[Node] = place.find_children("*", "Seat", true, false).filter(func(s: Node) -> bool: return her.seats.find((s as Seat).eye_position()).get("soft", false))
	check(soft.size() >= 30, "only %d seats give" % soft.size())
	for i: int in range(part, soft.size(), 4):
		var seat: Seat = soft[i] as Seat
		var what: String = "%s/%s" % [seat.get_parent().name, seat.name]
		if not await _sit(seat):
			check(false, "%s: she never sat down" % what)
			continue
		var all: Cushions = Cushions.current
		check(all.left_in(seat.eye_position()) == 1.0, "%s: nothing round it gives" % what)
		var cloth: Dictionary = CushionShape.of(all)
		var most: float = 0.0
		for j: int in cloth["was"].size():
			most = maxf(most, (cloth["was"][j] as Vector3).y - (cloth["now"][j] as Vector3).y)
		check(most > 0.015 and most < all.deep + 0.002, "%s: dented %.1f cm of the %.1f it has" % [what, most * 100.0, all.deep * 100.0])
		# The lowest of her against the cloth right under it.
		var into: float = -INF
		for v: Vector3 in shape.part(&"Jeans", ["pelvis"] as Array[String], 6):
			var near: float = 0.03
			var top: float = NAN
			for j: int in cloth["now"].size():
				var q: Vector3 = cloth["now"][j]
				var side: float = Vector2(q.x - v.x, q.z - v.z).length()
				if side < near and (cloth["faces"][j] as Vector3).y > 0.6 and absf((cloth["was"][j] as Vector3).y - v.y) < 0.13:
					near = side
					top = q.y
			if is_finite(top):
				into = maxf(into, top - v.y)
		check(into > -0.025 and into < 0.025, "%s: she is %.1f cm in the cloth under her" % [what, into * 100.0])
	# And the last one gives the dent back.
	var last: Seat = soft[part] as Seat
	await _sit(last)
	var eye: Vector3 = last.eye_position()
	await get_up()
	check(await until(func() -> bool: return her.mode == Person.Mode.GROUND, 400), "she never got up")
	await frames(20)
	var soon: float = Cushions.current.left_in(eye)
	check(soon > 0.4, "the dent had gone as soon as she was up (%.2f)" % soon)
	await frames(60 * 5)
	var later: float = Cushions.current.left_in(eye)
	check(later < soon and later > 0.02, "five seconds on, %.2f of it is left, from %.2f" % [later, soon])
	Engine.time_scale = 20.0
	await frames(60 * 15)
	Engine.time_scale = 1.0
	check(Cushions.current.dents.is_empty() and Cushions.current.pieces.is_empty(), "after minutes the seat is still being drawn dented")

func test_seats_take_her_shape_1() -> void:
	await _seats(0)

func test_seats_take_her_shape_2() -> void:
	await _seats(1)

func test_seats_take_her_shape_3() -> void:
	await _seats(2)

func test_seats_take_her_shape_4() -> void:
	await _seats(3)

# --- Curtains ------------------------------------------------------------------------------

func test_curtains_stir_as_she_passes() -> void:
	await _house()
	var c: Curtains = get_tree().get_first_node_in_group(&"curtains") as Curtains
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		(d as Door).shut()
	await _put(Vector3(0.9, 0.65, -0.95), -PI / 2.0)
	await frames(120)
	check(c.tail[2].length() < 0.002, "the curtain moves %.1f cm with nobody near it" % (c.tail[2].length() * 100.0))
	InputRouter.sim_move = Vector2(0, 1)
	var most: float = 0.0
	var wall: float = 0.0
	var other: float = 0.0
	for i: int in 60 * 7:
		if i == 90:
			InputRouter.sim_move = Vector2.ZERO
		await get_tree().physics_frame
		most = maxf(most, c.tail[2].length())
		other = maxf(other, c.tail[0].length())
		for k: int in c.panels.size():
			wall = maxf(wall, -c.tail[k].dot(Vector2(c.room.x, c.room.z)))
	check(most > 0.035 and most < 0.25, "she walked by and it swung %.1f cm" % (most * 100.0))
	check(other < most * 0.15, "the far window's curtain swung %.1f cm as well" % (other * 100.0))
	check(wall < 0.032, "a curtain went %.1f cm into the wall" % (wall * 100.0))
	check(c.tail[2].length() < most * 0.1, "it is still %.1f cm out long after" % (c.tail[2].length() * 100.0))
	# The breeze, once the front door is open.
	var door: Door = place.get_node(^"Cottage/FrontDoor") as Door
	door.interact(p)
	most = 0.0
	for i: int in 60 * 14:
		await get_tree().physics_frame
		most = maxf(most, c.tail[2].length())
	check(most > 0.015, "with the door open it only moved %.1f cm" % (most * 100.0))

# --- Prints --------------------------------------------------------------------------------

func test_wet_boots_leave_prints() -> void:
	await _house()
	var w: WetPrints = place.get_node(^"WetPrints") as WetPrints
	var director: GraphicsDirector = get_tree().get_first_node_in_group(&"graphics_director") as GraphicsDirector
	w.soles = 0.0
	await _put(Vector3(0, 0.05, 1.6), PI)
	InputRouter.sim_move = Vector2(0, 1)
	await frames(80)
	check(w.laid.is_empty(), "dry boots left %d prints" % w.laid.size())
	await _put(Vector3(0, 0.05, 1.6), PI)
	her.soak = 1.0
	her.soak_line = 1.0
	var landed: Array = []
	var hear: Callable = func(where: Vector3, left: bool, _pace: float) -> void: landed.append([where, left, her.foot_yaw(0 if left else 1)])
	await frames(5)
	w.laid.clear()
	her.foot_down.connect(hear)
	# At a walk: jogging, she would be on the grass by the end.
	InputRouter.sim_move = Vector2(0, 0.53)
	await frames(110)
	InputRouter.sim_move = Vector2.ZERO
	her.foot_down.disconnect(hear)
	var left_behind: Array = w.laid.filter(func(m: Dictionary) -> bool: return not m["pool"])
	check(landed.size() >= 4 and left_behind.size() >= landed.size() - 1, "%d footfalls left %d prints" % [landed.size(), left_behind.size()])
	for i: int in mini(landed.size(), left_behind.size()):
		var gap: Vector3 = (left_behind[i]["at"] as Vector3) + Vector3(sin(left_behind[i]["yaw"]), 0.0, cos(left_behind[i]["yaw"])) * 0.056 - (landed[i][0] as Vector3)
		check(gap.length() < 0.01 and left_behind[i]["left"] == landed[i][1] and is_equal_approx(left_behind[i]["yaw"], landed[i][2]), "print %d is %.1f cm from where that foot came down" % [i, gap.length() * 100.0])
		check(i == 0 or float(left_behind[i]["wet"]) <= float(left_behind[i - 1]["wet"]) + 0.001, "print %d is wetter than the one before" % i)
		var on: Dictionary = her.ground_at((left_behind[i]["at"] as Vector3) + Vector3.UP * 0.1)
		check(not on.is_empty() and absf(float(on["y"]) - (left_behind[i]["at"] as Vector3).y) < 0.01, "print %d is off the ground" % i)
	# Standing, she drips.
	await frames(150)
	check(w.laid.any(func(m: Dictionary) -> bool: return m["pool"]), "she stood there dripping and left no pool")
	# They dry, and then nothing is drawn.
	her.soak = 0.0
	await frames(3)
	director.set(&"_time", director.game_time() + 120.0)
	await frames(3)
	check(not w.visible and w.laid.is_empty(), "two minutes on, the prints are still drawn")
	# Grass drinks them.
	await _put(Vector3(-5.5, 1.2, 14.0), PI)
	w.soles = 1.0
	her.soak = 0.5
	her.soak_line = 1.0
	check(p.surface_below() == &"grass", "this isn't grass but %s" % p.surface_below())
	InputRouter.sim_move = Vector2(0, 1)
	await frames(60)
	check(w.laid.filter(func(m: Dictionary) -> bool: return p.surface_below(m["at"]) == &"grass").is_empty(), "she left prints on the grass")

# --- Her jumper ----------------------------------------------------------------------------

func test_jumper_feels_the_wind() -> void:
	await _house()
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		(d as Door).shut()
	await _put(Vector3(1.2, 0.65, -2.0), 0.0)
	await frames(240)
	var still: float = 0.0
	for i: int in 120:
		await get_tree().physics_frame
		still = maxf(still, her.cloth.off[0].length())
	check(her.is_indoors(her.position_now()), "the living room counts as outside")
	check(still < 0.010, "indoors and standing, her hem moves %.1f cm" % (still * 100.0))
	# Outside it goes the way the wind does, and further in a gust.
	await _put(Vector3(0, 0.05, 3.0), 0.0)
	check(not her.is_indoors(her.position_now()), "the patio counts as indoors")
	await frames(120)
	var along: float = 0.0
	var strong: Array[Vector2] = []
	for i: int in 60 * 20:
		await get_tree().physics_frame
		var wind: Vector2 = Breeze.current.at(her.position_now())
		var hem: Vector3 = her.global_transform.basis * her.cloth.off[0]
		along += Vector2(hem.x, hem.z).dot(wind.normalized())
		strong.append(Vector2(wind.length(), Vector2(hem.x, hem.z).length()))
	check(along / strong.size() > 0.004, "her hem hangs %.1f cm down the wind" % (along / strong.size() * 100.0))
	strong.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	@warning_ignore("integer_division")
	var third: int = strong.size() / 3
	var calm: float = 0.0
	var gust: float = 0.0
	for i: int in third:
		calm += strong[i].y / third
		gust += strong[-1 - i].y / third
	check(gust > calm * 1.3, "%.1f cm in the gusts, %.1f between them" % [gust * 100.0, calm * 100.0])
	# Running it streams behind her, and swings on when she stops.
	await _put(Vector3(0, 0.05, 1.6), PI)
	InputRouter.sim_move = Vector2(0, 1)
	InputRouter.sim_run = true
	await frames(75)
	check(her.cloth.off[0].z < -0.015, "running, her hem is %.1f cm behind her" % (-her.cloth.off[0].z * 100.0))
	InputRouter.clear_simulation()
	var on: float = -1.0
	for i: int in 45:
		await get_tree().physics_frame
		on = maxf(on, her.cloth.off[0].z)
	check(on > 0.004, "when she stopped it swung only %.1f cm on" % (on * 100.0))

## The built-in clock would make every lamp near by redraw its shadows each frame.
func test_nothing_new_uses_the_built_in_clock() -> void:
	var clock: RegEx = RegEx.create_from_string("\\bTIME\\b")
	var line_comment: RegEx = RegEx.create_from_string("//[^\n]*")
	var all: Array[String] = ["res://shaders/soft.gdshaderinc", "res://shaders/soft.gdshader", "res://shaders/soft_two_sided.gdshader", "res://shaders/unseen.gdshader", "res://shaders/curtain.gdshader", "res://shaders/wet_print.gdshader"]
	for f: String in DirAccess.get_files_at("res://shaders/person"):
		if f.get_extension() in ["gdshader", "gdshaderinc"]:
			all.append("res://shaders/person/" + f)
	check(all.size() > 12, "only %d shaders to read" % all.size())
	for f: String in all:
		var text: String = FileAccess.get_file_as_string(f)
		check(text != "", "%s could not be read" % f)
		check(clock.search(line_comment.sub(text, "", true)) == null, "%s uses TIME" % f)
