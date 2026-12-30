extends Node
## Looks for every part of her that goes through something, vertex by vertex, against what is drawn and not what she bumps into.
##   godot --headless --fixed-fps 60 --path . res://tests/touch_audit.tscn -- walk part=0/4 count=200
## Kinds: walk (about the rooms and the garden, at random but the same each time), stand (left alone close to things), seats, ground.
## part=I/N does the I-th of N shares, so that several can run at once. bare: without PersonTouch and PersonSoles, for comparison. where: names what she met by more
## than 2 cm, and with all, by more than 5 mm.
##
## From inside each limb a ray goes out to its skin. If it meets the house on the way, that skin has gone through it.

const SAMPLE: int = 4
## In front of the house, and up in the attic.
const START: Array[Vector3] = [Vector3(4.0, 0.1, 6.0), Vector3(-3.45, 3.52, -1.9)]
const LIMBS: Array[Array] = [
	# what, mesh, bones that carry it, where the rays start and end, how many of its vertices
	["fingers_l", &"Skin", ["index", "middle", "ring", "little", "thumb"], "_l", 110],
	["fingers_r", &"Skin", ["index", "middle", "ring", "little", "thumb"], "_r", 110],
	["palm_l", &"Skin", ["hand"], "_l", 40], ["palm_r", &"Skin", ["hand"], "_r", 40],
	["forearm_l", &"Jumper", ["forearm"], "_l", 60], ["forearm_r", &"Jumper", ["forearm"], "_r", 60],
	["upperarm_l", &"Jumper", ["upperarm"], "_l", 50], ["upperarm_r", &"Jumper", ["upperarm"], "_r", 50],
	["trunk", &"Jumper", ["spine", "clavicle"], "", 110],
	["hips", &"Jeans", ["pelvis"], "", 50],
	["thigh_l", &"Jeans", ["thigh"], "_l", 60], ["thigh_r", &"Jeans", ["thigh"], "_r", 60],
	["calf_l", &"Jeans", ["calf"], "_l", 50], ["calf_r", &"Jeans", ["calf"], "_r", 50],
	["foot_l", &"Boots", ["foot", "ball"], "_l", 60], ["foot_r", &"Boots", ["foot", "ball"], "_r", 60],
]

class Tally:
	var looked: int = 0
	var touched: int = 0
	var over_5: int = 0
	var over_20: int = 0
	var cut: int = 0
	var worst: float = 0.0
	var worst_at: String = ""

var world: Node3D
var p: Player
var her: Person
var probe: MeshProbe
var shape: PersonShape
var _joint_at: Dictionary[StringName, Vector3] = {}
var _joint_step: Dictionary[StringName, Vector3] = {}
var _steps: Dictionary[int, int] = {}
var tallies: Dictionary[String, Tally] = {}
var met: Dictionary[String, Vector2] = {}
var frames_seen: int = 0
var frames_bad: int = 0
var _args: PackedStringArray
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _picked: Dictionary[String, Array] = {}
var _space: PhysicsDirectSpaceState3D
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _was: String = ""

func _ready() -> void:
	_args = OS.get_cmdline_user_args()
	Settings.persist = false
	InputRouter.simulated = true
	world = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(world)
	for i: int in 4:
		await get_tree().physics_frame
	p = world.get_node(^"Player") as Player
	her = p.person
	if _args.has("bare"):
		PersonTouch.on = false
		her.gait.soles = null
	for whims: RandomNumberGenerator in [her.get(&"_rng"), her.face.get(&"_rng"), her.things.get(&"_rng")]:
		whims.seed = 11
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		(d as Door).shut()
	probe = MeshProbe.new(world)
	probe.nor = ["curtain", "leaf", "leaves", "house_soft", "house_hang", "planted", "stem", "fairy", "bulb"]
	add_child(probe)
	shape = PersonShape.new(her)
	_space = world.get_world_3d().direct_space_state
	_ray.collision_mask = MeshProbe.LAYER
	_ray.hit_back_faces = true
	for l: Array in LIMBS:
		tallies[l[0]] = Tally.new()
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

func _arg(name_: String, other: String) -> String:
	for a: String in _args:
		if a.begins_with(name_ + "="):
			return a.get_slice("=", 1)
	return other

func _mine(i: int) -> bool:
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
		out.append(from[_rng.randi() % from.size()])
	return out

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
	var places: PackedVector3Array = _places(int(_arg("count", "120")), 5)
	for i: int in places.size():
		var yaw: float = _rng.randf_range(-PI, PI)
		var run: bool = i % 5 == 4
		var drift: float = _rng.randf_range(-0.4, 0.4)
		if not _mine(i):
			continue
		await _put(places[i], yaw)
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
				_look(f)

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
		if not _mine(i / every):
			continue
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
				_look(f)

func _seats() -> void:
	var seats: Array[Node] = world.find_children("*", "Seat", true, false)
	for i: int in seats.size():
		if not _mine(i):
			continue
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
				_look(0)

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

func _points(l: Array) -> PackedVector3Array:
	var key: String = l[0]
	if not _picked.has(key):
		var bones: Array[String] = []
		for b: String in l[2]:
			for id: String in her.body.id:
				if id.begins_with(b) and id.ends_with(l[3]):
					bones.append(id)
		_picked[key] = [bones, maxi(roundi(float(shape.part(l[1], bones).size()) / int(l[4])), 1)]
	return shape.part(l[1], _picked[key][0], _picked[key][1])

func _bone(id: String) -> Vector3:
	return her.body.skeleton.global_transform * her.body.skeleton.get_bone_global_pose(her.body.id[StringName(id)]).origin

## The lines down the middle of a part, for its rays to start from.
func _cores(l: Array) -> PackedVector3Array:
	var s: String = l[3]
	match (l[0] as String).get_slice("_", 0):
		"fingers":
			var out: PackedVector3Array = PackedVector3Array()
			for f: String in l[2]:
				var a: Vector3 = _bone(f + "1" + s)
				var b: Vector3 = _bone(f + "2" + s)
				var c: Vector3 = _bone(f + "3" + s)
				out.append_array([a, b, b, c, c, c + (c - b).normalized() * 0.016])
			return out
		"palm":
			var out: PackedVector3Array = PackedVector3Array()
			for f: String in ["index", "middle", "ring", "little"]:
				out.append_array([_bone("hand" + s), _bone(f + "1" + s)])
			return out
		"forearm":
			return [_bone("forearm" + s), _bone("hand" + s)]
		"upperarm":
			return [_bone("upperarm" + s), _bone("forearm" + s)]
		"trunk":
			return [_bone("spine1"), _bone("spine4"), _bone("upperarm_l").lerp(_bone("upperarm_r"), 0.15), _bone("upperarm_l").lerp(_bone("upperarm_r"), 0.85)]
		"hips":
			return [_bone("thigh_l"), _bone("thigh_r")]
		"thigh":
			return [_bone("thigh" + s), _bone("calf" + s)]
		"calf":
			return [_bone("calf" + s), _bone("foot" + s)]
	return [_bone("foot" + s), _bone("ball" + s)]

func _hit(from: Vector3, to: Vector3) -> Dictionary:
	_ray.from = from
	_ray.to = to
	return _space.intersect_ray(_ray)

func _look(f: int) -> void:
	frames_seen += 1
	var bad: bool = false
	for l: Array in LIMBS:
		var t: Tally = tallies[l[0]]
		t.looked += 1
		var cores: PackedVector3Array = _cores(l)
		var deepest: float = 0.0
		var into: Dictionary = {}
		# The bones themselves come through it: this limb is on both sides.
		var through: bool = false
		if not (l[0] as String).begins_with("fingers") and not (l[0] as String).begins_with("foot"):
			for i: int in range(0, cores.size(), 2):
				var hit: Dictionary = _hit(cores[i], cores[i + 1])
				if not hit.is_empty() and not _soft(hit):
					through = true
					into = hit
		for v: Vector3 in _points(l):
			var from: Vector3 = Vector3.ZERO
			var least: float = INF
			for i: int in range(0, cores.size(), 2):
				var q: Vector3 = Geometry3D.get_closest_point_to_segment(v, cores[i], cores[i + 1])
				if q.distance_squared_to(v) < least:
					least = q.distance_squared_to(v)
					from = q
			var hit: Dictionary = _hit(from, v)
			if hit.is_empty() or _soft(hit):
				continue
			var way: Vector3 = v - (hit["position"] as Vector3)
			var deep: float = absf(way.dot(hit["normal"]))
			if deep > deepest:
				deepest = deep
				into = hit
		# Soles press a little into grass, and boots stand on things.
		if deepest > 0.002 or through:
			t.touched += 1
		if deepest > 0.005 or through:
			t.over_5 += 1
			bad = true
			var what: String = String(world.get_path_to((into["collider"] as Node).get_meta(&"mesh")))
			var so_far: Vector2 = met.get(what, Vector2.ZERO)
			met[what] = Vector2(so_far.x + 1.0, maxf(so_far.y, deepest))
			if _args.has("where") and deepest > (0.005 if _args.has("all") else 0.02):
				print("   %s f%d: %s %.1f cm%s into %s, she is at %s" % [_was, f, l[0], deepest * 100.0, " and through" if through else "", what, her.position_now().snappedf(0.01)])
		if deepest > 0.020 or through:
			t.over_20 += 1
		if through:
			t.cut += 1
		if deepest > t.worst:
			t.worst = deepest
			t.worst_at = "%s f%d %s" % [_was, f, String(world.get_path_to((into["collider"] as Node).get_meta(&"mesh")))]
	frames_bad += 1 if bad else 0

## Leaves, cloth on a rail and the like give way by themselves; a seat takes her shape.
func _soft(hit: Dictionary) -> bool:
	var m: MeshInstance3D = (hit["collider"] as Node).get_meta(&"mesh") as MeshInstance3D
	var above: Node = m
	while above != null and above != world:
		if above is HousePlant or above.get_script() != null and (above.get_script() as Script).resource_path.ends_with("curtains.gd"):
			return true
		above = above.get_parent()
	if her.mode == Person.Mode.SEAT and Cushions.current != null and Cushions.current.pieces.has(world.get_path_to(m)):
		return true
	var file: String = String(m.name).to_lower()
	return "leaves" in file or "curtain" in file or "foliage" in file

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
