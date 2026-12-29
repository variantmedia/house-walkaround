extends TestCase
## The close look at her by the fire: that it comes round without a jump, keeps clear of everything, keeps her face in
## the picture and well lit, and gives way as soon as anything is touched.

var place: Node3D
var p: Player
var her: Person
var view: PlayerCamera
var probe: MeshProbe

func before_each() -> void:
	if place == null:
		place = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		get_tree().root.add_child.call_deferred(place)
		await frames(4)
		p = place.get_node(^"Player") as Player
		her = p.person
		view = p.camera
	Settings.portraits = true
	InputRouter.clear_simulation()

func _sit(seat: Seat) -> bool:
	var way: Vector3 = Basis(Vector3.UP, seat.facing_yaw()) * Vector3.FORWARD
	p.reset_to_spawn()
	p.teleport(seat.eye_position() + way * 0.7 + Vector3.DOWN * 0.9, seat.facing_yaw())
	await frames(20)
	p.sit(seat)
	return await until(func() -> bool: return her.is_sat(), 560)

func _name(seat: Seat) -> String:
	return "%s/%s" % [seat.get_parent().name, seat.name]

## Every seat with a fire near enough.
func _by_fires() -> Array[Seat]:
	var out: Array[Seat] = []
	for n: Node in place.find_children("*", "Seat", true, false):
		var s: Seat = n as Seat
		for f: Node3D in her.fires:
			if absf(f.global_position.y - s.eye_position().y + 1.1) < 1.6 and Vector2(f.global_position.x - s.eye_position().x, f.global_position.z - s.eye_position().z).length() < Portrait.REACH + 0.2:
				out.append(s)
				break
	return out

## Follows the view until done. step: the furthest it goes in a frame; jerk: how much that changes; swing: how far it turns.
func _follow(seen: Dictionary, done: Callable, most: int) -> bool:
	for i: int in most:
		if done.call():
			return true
		await get_tree().process_frame
		var at: Vector3 = view.global_position
		if seen.has("at"):
			var step: Vector3 = at - (seen["at"] as Vector3)
			var swing: float = view.global_basis.get_rotation_quaternion().angle_to(seen["way"] as Quaternion)
			seen["step"] = maxf(seen["step"], step.length())
			seen["swing"] = maxf(seen["swing"], swing)
			if seen.has("last"):
				seen["jerk"] = maxf(seen["jerk"], (step - (seen["last"] as Vector3)).length())
			seen["last"] = step
		seen["at"] = at
		seen["way"] = view.global_basis.get_rotation_quaternion()
		if i % 5 == 0:
			for d: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
				var hit: Dictionary = probe.ray(at, at + view.global_basis * d * 0.12)
				if not hit.is_empty():
					var gap: float = (hit["position"] as Vector3).distance_to(at)
					if gap < float(seen["room"]):
						seen["room"] = gap
						seen["what"] = probe.model_of(hit)
	return done.call()

func _fresh() -> Dictionary:
	return {"step": 0.0, "jerk": 0.0, "swing": 0.0, "room": 0.12, "what": ""}

## Where in the picture something is: 0, 0 the middle, 1 the top edge or as far to the side.
func _in_picture(at: Vector3) -> Vector2:
	var q: Vector3 = view.global_transform.affine_inverse() * at
	return Vector2(q.x, q.y) / (-q.z * tan(deg_to_rad(view.fov * 0.5))) if q.z < 0.0 else Vector2(9.0, 9.0)

func _every(part: int) -> void:
	var seats: Array[Seat] = _by_fires()
	var got: int = 0
	for i: int in seats.size():
		if i % 3 != part:
			continue
		var name_: String = _name(seats[i])
		check(await _sit(seats[i]), name_ + ": she never sat")
		# Behind the chimney there is a fire near, but no warmth of it.
		if her.near_fire(Portrait.REACH) == null:
			continue
		await frames(200)
		if probe == null:
			probe = MeshProbe.new(place)
			add_child(probe)
		probe.feel(AABB(her.eyes() - Vector3(2.6, 1.6, 2.6), Vector3(5.2, 3.0, 5.2)))
		await frames(3)
		var seen: Dictionary = _fresh()
		InputRouter.quiet = Portrait.WAIT
		var came: bool = await _follow(seen, func() -> bool: return view.portrait.mix > 0.985, 780)
		check(came, "%s: the view never came round (%.2f)" % [name_, view.portrait.mix])
		if not came:
			continue
		got += 1
		# A while of it: she watches the fire, looks up, moves.
		var worst: Vector2 = Vector2.ZERO
		var hidden: int = 0
		var far: float = view.global_position.distance_to(her.eyes())
		for k: int in 40:
			await _follow(seen, func() -> bool: return false, 12)
			var eyes: Vector2 = _in_picture(her.eyes())
			worst = worst.max(eyes.abs())
			if not probe.ray(view.global_position, view.global_position.lerp(her.eyes(), 0.86)).is_empty():
				hidden += 1
		var bright: float = view.portrait.reading * (view.attributes as CameraAttributesPractical).exposure_multiplier
		print("    %s: %.2f m from her eyes, step %.1f cm, change %.2f cm, swing %.1f deg, room %.0f cm %s, eyes within %.2f %.2f, light %.2f to %.2f" % [name_, far, seen["step"] * 100.0, seen["jerk"] * 100.0, rad_to_deg(seen["swing"]), seen["room"] * 100.0, seen["what"], worst.x, worst.y, view.portrait.reading, bright])
		check(float(seen["step"]) < 0.030, "%s: the view went %.1f cm in a frame" % [name_, seen["step"] * 100.0])
		check(float(seen["jerk"]) < 0.0025, "%s: the view jerked by %.2f cm" % [name_, seen["jerk"] * 100.0])
		check(rad_to_deg(float(seen["swing"])) < 1.6, "%s: the view swung %.1f degrees in a frame" % [name_, rad_to_deg(seen["swing"])])
		check(float(seen["room"]) > 0.05, "%s: the view came within %.0f cm of %s" % [name_, seen["room"] * 100.0, seen["what"]])
		check(worst.x < 0.55 and worst.y < 0.70, "%s: her eyes left the middle of the picture: %s" % [name_, worst])
		check(hidden == 0, "%s: something stood before her face %d times of 40" % [name_, hidden])
		check(her.ghost < 0.01, "%s: she had faded" % name_)
		check(bright > 0.40 and bright < 0.95, "%s: her face is lit at %.2f" % [name_, bright])
		# A touch of the mouse, and it goes back.
		seen = _fresh()
		InputRouter.add_look(Vector2(0.02, 0.0))
		check(await _follow(seen, func() -> bool: return view.portrait.mix <= 0.0, 200), name_ + ": the view did not go back")
		check(float(seen["step"]) < 0.075 and float(seen["jerk"]) < 0.012, "%s: going back it went %.1f cm in a frame, and jerked by %.2f cm" % [name_, seen["step"] * 100.0, seen["jerk"] * 100.0])
		print("      back: step %.1f cm, change %.2f cm, room %.0f cm" % [seen["step"] * 100.0, seen["jerk"] * 100.0, seen["room"] * 100.0])
		check(float(seen["room"]) > 0.05, "%s: going back the view came within %.0f cm of %s" % [name_, seen["room"] * 100.0, seen["what"]])
		check(is_equal_approx((view.attributes as CameraAttributesPractical).exposure_multiplier, view.portrait.usual_light), name_ + ": the picture kept its brightness")
	check(got > 0, "no portraits at all")

func test_comes_round_1() -> void:
	await _every(0)

func test_comes_round_2() -> void:
	await _every(1)

func test_comes_round_3() -> void:
	await _every(2)

## Before it comes round, too: she leans forward, sits back and warms her hands, and the view goes with her softly.
func test_view_is_steady_as_she_settles() -> void:
	Settings.portraits = false
	for seat: Seat in _by_fires():
		if not _name(seat) in ["Garden/Seat3", "Garden/Seat4", "Cottage/Seat5"]:
			continue
		check(await _sit(seat), _name(seat) + ": she never sat")
		await frames(150)
		for manner: int in [2, 0, 4, 1]:
			her.set(&"_next_seat_habit", 9999.0)
			her.make_comfortable(manner, 0)
			# From one drawn frame to the next, whatever kind the wait before this ended on.
			await get_tree().process_frame
			var at: Vector3 = view.global_position
			var last: Vector3 = Vector3.INF
			var worst: float = 0.0
			for i: int in 200:
				await get_tree().process_frame
				var step: Vector3 = view.global_position - at
				if last.is_finite():
					worst = maxf(worst, (step - last).length())
				at = view.global_position
				last = step
			check(worst < 0.006, "%s: as she settles (%d) the view jerked by %.2f cm" % [_name(seat), manner, worst * 100.0])

func _chair() -> Seat:
	var best: Seat = null
	for s: Seat in _by_fires():
		if _name(s) == "Cottage/Seat5":
			best = s
	return best

func test_anything_touched_ends_it() -> void:
	check(await _sit(_chair()), "she never sat")
	await frames(120)
	var touches: Dictionary[String, Callable] = {
		"moving the mouse": func() -> void: InputRouter.add_look(Vector2(0.01, 0.0)),
		"pressing E": func() -> void: InputRouter.interact_pressed.emit(),
		"looking closely": func() -> void: InputRouter.sim_close = true,
		"walking off": func() -> void: InputRouter.sim_move = Vector2(0.0, 1.0),
	}
	for what: String in touches:
		if not her.is_sat():
			check(await _sit(_chair()), "she never sat again")
		await until(func() -> bool: return not her.things.moving(), 300)
		InputRouter.quiet = Portrait.WAIT
		check(await until(func() -> bool: return view.portrait.mix > 0.5, 500), "no portrait before %s: %.2f, quiet %.1f, sat %s, %s" % [what, view.portrait.mix, InputRouter.quiet, her.is_sat(), her.near_fire(3.2)])
		touches[what].call()
		await frames(3)
		InputRouter.sim_move = Vector2.ZERO
		check(not view.portrait.is_on(), what + " did not end it")
		check(await until(func() -> bool: return view.portrait.mix <= 0.0, 200), what + ": the view did not go back")
		InputRouter.sim_close = false
		await frames(40)

func test_only_when_it_should() -> void:
	check(await _sit(_chair()), "she never sat")
	await frames(60)
	check(InputRouter.quiet < Portrait.WAIT and not view.portrait.is_on(), "it began before the wait was over")
	Settings.portraits = false
	InputRouter.quiet = Portrait.WAIT
	await frames(200)
	check(view.portrait.mix <= 0.0, "it came although it is switched off")
	Settings.portraits = true
	InputRouter.sim_close = true
	await frames(60)
	InputRouter.quiet = Portrait.WAIT
	await frames(60)
	check(view.portrait.mix <= 0.0, "it came while looking through her eyes")
	InputRouter.sim_close = false
	# The library has no fire.
	for n: Node in place.find_children("*", "Seat", true, false):
		if _name(n as Seat) == "Annex/Seat2":
			check(await _sit(n as Seat), "she never sat in the library")
	InputRouter.quiet = Portrait.WAIT
	await frames(200)
	check(view.portrait.mix <= 0.0, "it came with no fire near")

func test_lamps_come_back_up() -> void:
	check(await _sit(_chair()), "she never sat")
	await frames(120)
	var lamps: Dictionary[OmniLight3D, float] = {}
	for n: Node in place.find_children("*", "OmniLight3D", true, false):
		# Lanterns flicker by themselves.
		if n.get_script() == null and not n.get_parent() is Fireplace:
			lamps[n as OmniLight3D] = (n as OmniLight3D).light_energy
	InputRouter.quiet = Portrait.WAIT
	check(await until(func() -> bool: return view.portrait.mix > 0.95, 700), "no portrait")
	var down: int = 0
	for l: OmniLight3D in lamps:
		if l.light_energy < lamps[l] * 0.6:
			down += 1
	check(down > 0 and down < lamps.size(), "%d of %d lamps went down: it should be those near her" % [down, lamps.size()])
	InputRouter.add_look(Vector2(0.02, 0.0))
	check(await until(func() -> bool: return view.portrait.mix <= 0.0, 300), "the view did not go back")
	await frames(3)
	for l: OmniLight3D in lamps:
		check(l.light_energy == lamps[l], "%s was left at %.2f of its brightness" % [l.get_path(), l.light_energy / lamps[l]])

func test_fire_shows_in_her_eyes() -> void:
	check(await _sit(_chair()), "she never sat")
	await frames(120)
	var eye: MeshInstance3D = her.find_children("Eye", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var tear: MeshInstance3D = her.find_children("Tear", "MeshInstance3D", true, false)[0] as MeshInstance3D
	check(float(eye.get_instance_shader_parameter(&"fire_glow")) > 0.3, "no fire in her eyes beside one")
	check((eye.get_instance_shader_parameter(&"fire_at") as Vector3).distance_to((her.near_fire(4.0) as Fireplace).light.global_position) < 0.3, "the fire in her eyes is not where the fire is")
	check(tear.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "the wet of her eyes casts a shadow")
	p.reset_to_spawn()
	await frames(200)
	check(float(eye.get_instance_shader_parameter(&"fire_glow")) < 0.01, "fire in her eyes with none near")
