extends TouchLook
## Looks for every part of her that goes through something, vertex by vertex, against what is drawn and not what she bumps into.
##   godot --headless --fixed-fps 60 --path . res://tests/touch_audit.tscn -- walk part=0/4 count=200
## Kinds: walk (about the rooms and the garden, at random but the same each time), stand (left alone close to things), seats, ground.
## part=I/N does the I-th of N shares, so that several can run at once. bare: without PersonTouch and PersonSoles, for comparison. where: names what she met by more
## than 2 cm, and with all, by more than 5 mm. only=22,40 does those by themselves, as they are numbered in what where prints, or seats by name: Annex/Seat5.
## whims=3 has her in other moods, where she would do the same things every time.

const SAMPLE: int = 4
## In front of the house, and up in the attic.
const START: Array[Vector3] = [Vector3(4.0, 0.1, 6.0), Vector3(-3.45, 3.52, -1.9)]
var _joint_at: Dictionary[StringName, Vector3] = {}
var _joint_step: Dictionary[StringName, Vector3] = {}
var _steps: Dictionary[int, int] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	_args = OS.get_cmdline_user_args()
	Settings.persist = false
	InputRouter.simulated = true
	var house: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(house)
	for i: int in 4:
		await get_tree().physics_frame
	begin(house)
	if _args.has("bare"):
		PersonTouch.on = false
		her.gait.soles = null
	_whims(0)
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		(d as Door).shut()
	# What is measured against is taken from the doors as they stand, so not while they swing.
	for i: int in 90:
		await get_tree().physics_frame
	if _args.has("places"):
		var all: PackedVector3Array = _walkable()
		var by: Dictionary[int, int] = {}
		for at: Vector3 in all:
			by[roundi(at.y * 2.0)] = by.get(roundi(at.y * 2.0), 0) + 1
		print("%d places, by height in half metres %s" % [all.size(), by])
	elif _args.has("walk"):
		await _walks()
	elif _args.has("stand"):
		await _stands()
	elif _args.has("seats"):
		await _seats()
	elif _args.has("ground"):
		await _ground()
	_report()
	get_tree().quit()

## The same whims at each place every time, so that what is found there can be looked at by itself.
func _whims(number: int) -> void:
	for whims: RandomNumberGenerator in [her.get(&"_rng"), her.face.get(&"_rng"), her.things.get(&"_rng")]:
		whims.seed = 11 + number + 1000 * int(_arg("whims", "0"))
	her.set(&"_time", 0.0)
	her.set(&"_weight_goal", 0.8)
	her.gait.weight = 0.8
	her.gait.stood = 1.0

func _arg(name_: String, other: String) -> String:
	for a: String in _args:
		if a.begins_with(name_ + "="):
			return a.get_slice("=", 1)
	return other

func _mine(i: int, name_: String = str(i)) -> bool:
	var only: String = _arg("only", "")
	if only != "":
		return name_ in only.split(",")
	var part: String = _arg("part", "0/1")
	return i % int(part.get_slice("/", 1)) == int(part.get_slice("/", 0))

## Places all over the house and garden that she can walk to, always the same ones.
func _places(count: int, seed_: int) -> PackedVector3Array:
	_rng.seed = seed_
	var all: PackedVector3Array = _walkable()
	var rooms: PackedVector3Array = PackedVector3Array()
	var garden: PackedVector3Array = PackedVector3Array()
	for at: Vector3 in all:
		if her.is_indoors(at):
			rooms.append(at)
		elif Vector2(at.x, at.z).length() < 17.0:
			garden.append(at)
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in count:
		# Three in four are indoors, where there is more to touch.
		var from: PackedVector3Array = rooms if i % 4 < 3 else garden
		out.append(_drawn(from, "%d %d" % [seed_, i]))
	return out

## One of these places by lot. Each has a lot of its own, so a chair that is moved changes the few walks by it and no others.
func _drawn(from: PackedVector3Array, lot: String) -> Vector3:
	var least: int = 1 << 62
	var best: Vector3 = from[0]
	for at: Vector3 in from:
		var one: int = hash("%s %d %d %d" % [lot, roundi(at.x * 4.0), roundi(at.y), roundi(at.z * 4.0)])
		if one < least:
			least = one
			best = at
	return best

## Every place, a quarter of a metre apart, that steps from the garden lead to.
func _walkable() -> PackedVector3Array:
	const APART: float = 0.25
	var out: PackedVector3Array = PackedVector3Array()
	var been: Dictionary[Vector3i, bool] = {}
	var next: PackedVector3Array = PackedVector3Array(START)
	var past: Array[RID] = [p.get_rid()]
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		past.append((d as Door).get_rid())
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	while not next.is_empty():
		var at: Vector3 = next[-1]
		next.remove_at(next.size() - 1)
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * (Player.STEP_HEIGHT + 0.001), at + Vector3.DOWN * 0.5, 1, past)
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty() or (hit["normal"] as Vector3).y < 0.6:
			continue
		at = hit["position"]
		var key: Vector3i = Vector3i((at / Vector3(APART, 0.3, APART)).round())
		if been.has(key) or Vector2(at.x, at.z).length() > 22.0:
			continue
		been[key] = true
		var clear: bool = p.can_stand_at(at + Vector3.UP * 0.02)
		if not clear and past.size() > 1:
			# In a doorway only the door is in the way.
			for d: Node in get_tree().get_nodes_in_group(&"doors"):
				clear = clear or Vector2((d as Door).global_position.x - at.x, (d as Door).global_position.z - at.z).length() < 1.1 and absf((d as Door).global_position.y - at.y) < 0.5
		if not clear:
			continue
		if (hit["normal"] as Vector3).y > 0.9 and WaterVolume.find_at(get_tree(), at, 0.3) == null and p.can_stand_at(at + Vector3.UP * 0.02):
			out.append(at + Vector3.UP * 0.02)
		for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			next.append(at + way * APART)
	return out

func _put(at: Vector3, yaw: float) -> void:
	InputRouter.clear_simulation()
	if p.state_name() == &"Seated":
		p.change_state(&"Walking")
	her.soak = 0.0
	probe.feel(AABB(at - Vector3(3.0, 1.0, 3.0), Vector3(6.0, 3.4, 6.0)))
	p.teleport(at, yaw)
	for i: int in 6:
		await get_tree().physics_frame

func _walks() -> void:
	var places: PackedVector3Array = _places(int(_arg("count", "120")), int(_arg("seed", "5")))
	for i: int in places.size():
		var yaw: float = _rng.randf_range(-PI, PI)
		var run: bool = i % 5 == 4
		var drift: float = _rng.randf_range(-0.4, 0.4)
		if not _mine(i):
			continue
		_whims(i)
		# In another mood she comes from a little further back, so that another part of her stride gets there.
		var from: Vector3 = places[i] + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, 0.11 * int(_arg("whims", "0")))
		await _put(from if p.can_stand_at(from) else places[i], yaw)
		_was = "walk %d" % i
		InputRouter.sim_move = Vector2(drift, 1.0)
		InputRouter.sim_run = run
		for f: int in 150:
			# On along whatever is in the way, then she is left there.
			if f == 100:
				InputRouter.sim_move = Vector2.ZERO
			await get_tree().physics_frame
			_steadily(f)
			if f % SAMPLE == 0:
				see(f)

func _stands() -> void:
	var c: Contacts = Contacts.of_house()
	var places: PackedVector3Array = PackedVector3Array()
	var ways: PackedFloat32Array = PackedFloat32Array()
	_rng.seed = 9
	for r: Dictionary in c.rests:
		var out: Vector3 = r["out"]
		var at: Vector3 = r["at"]
		var hit: Dictionary = p._raycast(at + out * 0.29, at + out * 0.29 + Vector3.DOWN * 1.4)
		if not hit.is_empty() and p.can_stand_at((hit["position"] as Vector3) + Vector3.UP * 0.02):
			places.append((hit["position"] as Vector3) + Vector3.UP * 0.02)
			ways.append(atan2(out.x, out.z) + _rng.randf_range(-PI, PI))
	var every: int = maxi(roundi(float(places.size()) / int(_arg("count", "60"))), 1)
	for i: int in range(0, places.size(), every):
		@warning_ignore("integer_division")
		if not _mine(i / every, str(i)):
			continue
		_whims(i)
		await _put(places[i], ways[i])
		_was = "stand %d" % i
		# What she gets up to: each habit in turn, close to something.
		@warning_ignore("integer_division")
		var habit: StringName = Person.HABITS.keys()[(i / every) % Person.HABITS.size()]
		her.set(&"_next_lean", 99.0)
		her.set(&"_idle", 1.0)
		her.set(&"_habit", habit)
		her.set(&"_habit_at", 0.0)
		for f: int in 200:
			await get_tree().physics_frame
			_steadily(f)
			if f % (SAMPLE * 2) == 0:
				see(f)

func _seats() -> void:
	var seats: Array[Node] = world.find_children("*", "Seat", true, false)
	for i: int in seats.size():
		if not _mine(i, str(world.get_path_to(seats[i]))):
			continue
		_whims(i)
		var s: Seat = seats[i] as Seat
		var eye: Vector3 = s.eye_position()
		probe.feel(AABB(eye - Vector3(2.0, 1.8, 2.0), Vector3(4.0, 3.0, 4.0)))
		if p.state_name() == &"Seated":
			p.change_state(&"Walking")
		p.teleport(eye + Basis(Vector3.UP, s.facing_yaw()) * Vector3(0.0, -1.0, -0.8), s.facing_yaw())
		p.sit(s)
		_was = "seat %s" % world.get_path_to(s)
		for f: int in 400:
			await get_tree().physics_frame
			if her.is_sat():
				break
		for manner: int in 3:
			for way: int in 4:
				if way == 3 and (manner == 2 or her.get(&"_plan")["lifts"]):
					continue
				her.make_comfortable(manner, way)
				her.set(&"_next_seat_habit", INF)
				for f: int in 110:
					await get_tree().physics_frame
				_was = "seat %s, hands %d, feet %d" % [world.get_path_to(s), manner, way]
				see(0)

## Where the soles are against what is drawn under them.
func _ground() -> void:
	var places: PackedVector3Array = _places(int(_arg("count", "400")), 21)
	var by: Dictionary[StringName, PackedFloat32Array] = {}
	for i: int in places.size():
		if not _mine(i):
			continue
		await _put(places[i], _rng.randf_range(-PI, PI))
		for f: int in 10:
			await get_tree().physics_frame
		for k: int in 2:
			var on: StringName = p.surface_below(her.global_transform * her.body.ball_of(k))
			var worst: float = -INF
			for v: Vector3 in _points(LIMBS[14 + k]):
				if v.y > (her.global_transform * her.body.ball_of(k)).y - 0.02:
					continue
				var hit: Dictionary = probe.ray(v + Vector3.UP * 0.12, v + Vector3.DOWN * 0.15)
				if not hit.is_empty():
					worst = maxf(worst, (hit["position"] as Vector3).y - v.y)
			if is_finite(worst):
				var list: PackedFloat32Array = by.get(on, PackedFloat32Array())
				list.append(worst)
				by[on] = list
				if absf(worst) > 0.012 and _args.has("where"):
					print("   sole %.1f mm %s at %s on %s" % [absf(worst) * 1000.0, "in" if worst > 0.0 else "over", (her.global_transform * her.body.ball_of(k)).snappedf(0.01), on])
	for on: StringName in by:
		var list: PackedFloat32Array = by[on]
		list.sort()
		@warning_ignore("integer_division")
		print("ground %s: %d soles, lowest point against what is drawn: from %.1f mm over to %.1f mm in, middle %.1f, one in ten beyond %.1f / %.1f" % [on, list.size(), -list[0] * 1000.0, list[-1] * 1000.0, list[list.size() / 2] * 1000.0, list[list.size() / 10] * 1000.0, list[list.size() * 9 / 10] * 1000.0])

## Whatever keeps her clear must not make her twitch: how much each joint's way changes from one frame to the next.
func _steadily(f: int) -> void:
	const JOINTS: Array[StringName] = [&"hand_l", &"hand_r", &"forearm_l", &"forearm_r", &"calf_l", &"calf_r", &"foot_l", &"foot_r", &"head", &"index3_l", &"index3_r"]
	for i: int in JOINTS.size():
		var at: Vector3 = her.body.at(JOINTS[i])
		var step: Vector3 = at - _joint_at.get(JOINTS[i], at)
		if f > 2:
			var jerk: float = step.distance_to(_joint_step[JOINTS[i]])
			_steps[i * 3] = _steps.get(i * 3, 0) + 1
			if jerk > 0.006:
				_steps[i * 3 + 1] = _steps.get(i * 3 + 1, 0) + 1
			if jerk > 0.02:
				_steps[i * 3 + 2] = _steps.get(i * 3 + 2, 0) + 1
				if _args.has("twitches"):
					print("   twitch %s f%d: %s %.1f cm" % [_was, f, JOINTS[i], jerk * 100.0])
		_joint_at[JOINTS[i]] = at
		_joint_step[JOINTS[i]] = step

func _report() -> void:
	for i: int in 11:
		if _steps.has(i * 3):
			print("STEADY %d %d %d %d" % [i, _steps[i * 3], _steps.get(i * 3 + 1, 0), _steps.get(i * 3 + 2, 0)])
	print("TOTAL seen=%d bad=%d" % [frames_seen, frames_bad])
	for l: Array in LIMBS:
		var t: Tally = tallies[l[0]]
		print("LIMB %s looked=%d touched=%d over5=%d over20=%d cut=%d worst=%.1f | %s" % [l[0], t.looked, t.touched, t.over_5, t.over_20, t.cut, t.worst * 100.0, t.worst_at])
	var names: Array = met.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return met[a].x > met[b].x)
	for n: String in names.slice(0, 25):
		print("MET %d %.1f %s" % [met[n].x, met[n].y * 100.0, n])
