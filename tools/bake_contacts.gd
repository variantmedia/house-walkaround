extends Node
## Finds everything in the finished house a hand or a hip could meet, and writes models/person/contacts.res.
## Run after the world or its furniture changes:
##   godot --headless --path . res://tools/bake_contacts.tscn
##
## Two sources. The pipeline declares what it knows about its own models (tools/pipeline/build_touches.json):
## those are moved to every copy in the world and pulled onto the mesh. What nothing declares, such as the
## downloaded chairs and cookers, is felt for: from everywhere she can stand indoors, in every direction,
## is there an edge at leaning height with room for her in front of it?

const TOUCHES: String = "res://tools/pipeline/build_touches.json"
const OUT: String = "res://models/person/contacts.res"
## The furthest a declared point may be from the mesh it describes.
const SLACK: float = 0.01
## Edges between these heights over her feet are worth leaning on or resting a hand on.
const LOW: float = 0.70
const HIGH: float = 1.18
const GRID: float = 0.14
const WAYS: int = 16
## Not for leaning on, whatever their height.
const LEAVE_ALONE: Array[String] = ["lamp", "lantern", "plant", "palm", "monstera", "fern", "snake", "pothos", "herbs", "violet", "ivy", "calathea", "fiddle", "heart", "spider",
	"vase", "tray", "books", "book_stack", "candle", "basket", "hearth", "clock", "umbrella", "setting", "touches", "cocoa", "wisp", "kettle", "pot_", "coffee", "tea_set", "chess", "cue", "darts",
	"carrot", "apple", "bowl", "bottles", "stove", "blanket", "pillow", "beanbag", "lemon", "ladder", "games", "door_", "towels", "print_", "picture", "television", "slippers", "yarn", "throw", "lights", "shelf"]

var world: Node
var player: Player
var probe: MeshProbe
var out: Contacts = Contacts.new()
var _missed: int = 0

func _ready() -> void:
	Settings.persist = false
	InputRouter.simulated = true
	world = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(world)
	await get_tree().physics_frame
	player = world.get_node("Player") as Player
	# An open door may have its far knob against a wall.
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		(d as Door).shut()
	await get_tree().physics_frame
	probe = MeshProbe.new(world)
	add_child(probe)
	var placed: Array = _placed()
	for p: Array in placed:
		for q: Vector3 in _points(p):
			probe.feel(AABB(q - Vector3.ONE * 0.08, Vector3.ONE * 0.16))
	var rooms: Array[AABB] = (world.find_children("LightZones", "", true, false)[0] as LightZones).zones
	for r: AABB in rooms:
		probe.feel(r)
	for n: Node in world.find_children("*", "Seat", true, false):
		probe.feel(AABB((n as Node3D).global_position - Vector3(1.3, 1.7, 1.3), Vector3(2.6, 2.6, 2.6)))
	for i: int in 3:
		await get_tree().physics_frame
	for p: Array in placed:
		_declared(p[0], p[1])
	var given: int = out.rests.size()
	for r: AABB in rooms:
		_feel_round(r)
	_chair_backs()
	for r: Dictionary in out.rests:
		_measure(r)
	for j: Dictionary in out.jambs:
		_measure_jamb(j)
	_report()
	var err: Error = ResourceSaver.save(out, OUT)
	print("contacts: %d rails, %d holds, %d rests (%d felt for), %d jambs from %d meshes, %d missed, %s" % [out.rails.size(), out.holds.size(), out.rests.size(), out.rests.size() - given, out.jambs.size(), probe.count(), _missed, error_string(err)])
	get_tree().quit(1 if _missed > 0 else 0)

## Every copy of a model the pipeline said something about, as [node, touch].
func _placed() -> Array:
	var known: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TOUCHES))
	var list: Array = []
	for n: Node in world.find_children("*", "Node3D", true, false):
		for t: Dictionary in known.get(n.scene_file_path, []):
			list.append([n, t])
	return list

func _points(p: Array) -> PackedVector3Array:
	var made: PackedVector3Array = PackedVector3Array()
	for q: Array in p[1]["pts"]:
		made.append((p[0] as Node3D).global_transform * _vec(q))
	# Long rails are looked at all the way along.
	if made.size() == 2:
		var n: int = maxi(ceili(made[0].distance_to(made[1]) / 0.10), 1)
		var a: Vector3 = made[0]
		var b: Vector3 = made[1]
		made.clear()
		for i: int in n + 1:
			made.append(a.lerp(b, float(i) / n))
	return made

func _vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _declared(node: Node3D, t: Dictionary) -> void:
	var kind: StringName = StringName(t["kind"])
	var turn: Basis = node.global_basis.orthonormalized()
	var way_out: Vector3 = (turn * _vec(t["out"])).normalized()
	var along: Vector3 = (turn * _vec(t["along"])).normalized()
	var points: PackedVector3Array = _points([node, t])
	var what: String = "%s %s" % [world.get_path_to(node), kind]
	# Glasses hanging upside down in a rack are not for taking.
	if kind == &"cup" and along.y < 0.5:
		return
	if kind == &"jamb":
		var feet: Vector3 = points[0]
		@warning_ignore("integer_division")
		if not _pulled(points[points.size() * 6 / 10], way_out, 0.05, what).is_empty():
			out.jambs.append({"at": feet, "out": way_out})
		return
	# Nor are glasses with another in front of them, until that one has gone.
	if kind == &"cup" and _pulled(points[0], way_out, 0.018, what).is_empty():
		return
	var on: PackedVector3Array = PackedVector3Array()
	for q: Vector3 in points:
		# The very ends of a rail are buried in its posts.
		var edge: bool = points.size() > 2 and (q == points[0] or q == points[-1])
		var hit: Dictionary = _pulled(q, way_out, 0.018 if kind == &"cup" else 0.05, "" if edge else what)
		if not hit.is_empty():
			on.append(hit["position"])
	if on.size() < points.size() * 0.7:
		_missed += 1
		print("   MISSED %s: only %d of %d points are on it" % [what, on.size(), points.size()])
	if on.is_empty():
		return
	var scale_: float = node.global_basis.get_scale().x
	match kind:
		&"rail":
			if on.size() < 3:
				return
			var level: bool = absf(on[0].y - on[-1].y) < 0.05
			out.rails.append({"points": on, "out": way_out, "size": float(t["size"]), "sloped": not level})
			if level:
				var side: Vector3 = Vector3.UP.cross((on[-1] - on[0]).normalized())
				for q: Vector3 in on:
					for s: float in [1.0, -1.0]:
						_offer(q + side * s * float(t["size"]) * 0.5, side * s, float(t["size"]), &"rail", node.scene_file_path)
		&"flight":
			out.flights.append({"edges": on, "wide": float(t["size"])})
		&"edge":
			for q: Vector3 in on:
				_offer(q, way_out if absf(way_out.y) < 0.5 else along, 0.3, &"edge", node.scene_file_path)
		_:
			var back: Transform3D = node.global_transform.affine_inverse()
			@warning_ignore("integer_division")
			var middle: Vector3 = on[on.size() / 2]
			out.holds.append({"kind": kind, "owner": String(world.get_path_to(node)), "at": back * middle, "out": (back.basis * way_out).normalized(), "along": (back.basis * along).normalized(), "size": float(t["size"]) * scale_})

## A declared point pulled onto the mesh, or nothing (and a complaint) if the mesh is not where the pipeline said.
func _pulled(at: Vector3, way_out: Vector3, reach: float, what: String) -> Dictionary:
	# An edge is described from the front but lies on top.
	var from: Vector3 = way_out if not what.ends_with("edge") else Vector3.UP
	var hit: Dictionary = probe.snap(at, from, reach)
	if hit.is_empty() or (hit["position"] as Vector3).distance_to(at) > SLACK:
		# A post or another rail standing on this one here is no mistake.
		var over: bool = not hit.is_empty() and ((hit["position"] as Vector3) - at).dot(from) > 0.0
		if what != "" and not over:
			_missed += 1
			print("   MISSED %s at %s: %s" % [what, at.snappedf(0.001), "nothing there" if hit.is_empty() else "%.1f cm off" % ((hit["position"] as Vector3).distance_to(at) * 100.0)])
		return {}
	return hit

## Keeps an edge if she can stand in front of it.
func _offer(at: Vector3, way_out: Vector3, deep: float, kind: StringName, model: String, away: float = 0.30) -> void:
	var under: Dictionary = player._raycast(at + way_out * away, at + way_out * away + Vector3.DOWN * 1.35)
	if under.is_empty():
		return
	var feet: Vector3 = under["position"]
	var tall: float = at.y - feet.y
	if tall < LOW or tall > HIGH or not player.can_stand_at(feet + Vector3.UP * 0.02, 0.17):
		return
	for i: int in out.rests_near(at, GRID * 0.8):
		if (out.rests[i]["out"] as Vector3).dot(way_out) > 0.7:
			return
	out.rests.append({"at": at, "out": way_out, "deep": deep, "kind": kind, "model": model})
	out.file(out.rests.size() - 1)

## The top of every chair back and sofa back that she can get behind. They are carved and rounded, so they are
## found from the seat instead: go back from where she sits, up to the ridge. What is learned at one chair is
## then tried on every other copy of it, because some chairs at the table have no seat of their own.
func _chair_backs() -> void:
	var learned: Dictionary = {}
	for n: Node in world.find_children("*", "Seat", true, false):
		var s: Seat = n as Seat
		var way: Vector3 = Basis(Vector3.UP, s.facing_yaw()) * Vector3.FORWARD
		var chair: Node3D = _back(s.eye_position(), way)
		if chair != null and not learned.has(chair.scene_file_path) and chair.global_position.distance_to(s.eye_position()) < 1.6:
			var back: Transform3D = chair.global_transform.affine_inverse()
			learned[chair.scene_file_path] = [back * s.eye_position(), back.basis * way]
	for n: Node in world.find_children("*", "Node3D", true, false):
		if learned.has(n.scene_file_path):
			var chair: Node3D = n as Node3D
			_back(chair.global_transform * (learned[n.scene_file_path][0] as Vector3), (chair.global_basis * (learned[n.scene_file_path][1] as Vector3)).normalized())

func _back(eye: Vector3, way: Vector3) -> Node3D:
	var chair: Node3D = null
	for i: int in [0, -1, 1, -2, 2, -3, 3]:
		var ridge: Vector3 = probe.ridge(eye + Vector3.UP.cross(way) * 0.10 * i, way)
		if not ridge.is_finite():
			continue
		var hit: Dictionary = probe.snap(ridge, Vector3.UP, 0.03)
		var model: String = probe.model_of(hit)
		if not _left_alone(model):
			_offer(ridge, -way, 0.03, &"back", model, 0.42)
			if chair == null:
				chair = probe.node_of(hit)
	return chair

# --- Feeling round a room -----------------------------------------------------------

func _feel_round(room: AABB) -> void:
	var x: float = room.position.x
	while x < room.end.x:
		var z: float = room.position.z
		while z < room.end.z:
			var from: Vector3 = Vector3(x, minf(room.end.y - 0.1, room.position.y + 2.2), z)
			var floor_: Dictionary = player._raycast(from, Vector3(x, room.position.y, z))
			if not floor_.is_empty() and player.can_stand_at((floor_["position"] as Vector3) + Vector3.UP * 0.02, 0.17):
				for i: int in WAYS:
					_feel_toward(floor_["position"], Basis(Vector3.UP, TAU * i / WAYS) * Vector3.FORWARD)
			z += GRID
		x += GRID

func _feel_toward(feet: Vector3, way: Vector3) -> void:
	var edge: float = _edge(feet, way)
	if edge < 0.0:
		return
	# Square on: the edge must run across her, and for at least a hand's width each way.
	var side: Vector3 = Vector3.UP.cross(way)
	var l: float = _edge(feet + side * 0.09, way)
	var r: float = _edge(feet - side * 0.09, way)
	if l < 0.0 or r < 0.0 or absf(l + r - edge * 2.0) > 0.03 or absf(l - r) > 0.05:
		return
	var along: Vector3 = (side * 0.18 + way * (l - r)).normalized()
	var way_out: Vector3 = along.cross(Vector3.UP).normalized()
	if way_out.dot(way) > 0.0:
		way_out = -way_out
	var at: Vector3 = feet + way * edge
	var hit: Dictionary = probe.ray(at + way * 0.012 + Vector3.UP * (HIGH + 0.05), at + way * 0.012 + Vector3.UP * (LOW - 0.05))
	if hit.is_empty():
		return
	var model: String = probe.model_of(hit)
	if _left_alone(model):
		return
	at.y = (hit["position"] as Vector3).y
	# Nothing standing on it where her hand goes, and air above it for her to bend into.
	var deep: float = 0.0
	while deep < 0.36 and absf(probe.under(at + way * (deep + 0.03) + Vector3.UP * 0.20, 0.26) - at.y) < 0.025:
		deep += 0.03
	if deep < 0.03:
		return
	# Room for a forearm's width, so not between the spindles of a stair.
	for s: float in [-0.09, -0.045, 0.0, 0.045, 0.09]:
		for h: float in [0.10, 0.22]:
			var from: Vector3 = at + side * s + Vector3.UP * h
			if not probe.ray(from - way * 0.12, from + way * clampf(deep, 0.09, 0.15)).is_empty():
				return
	_offer(at, way_out, deep, &"top", model)

func _left_alone(model: String) -> bool:
	return LEAVE_ALONE.any(func(w: String) -> bool: return w in model.get_file())

## How far ahead of her feet something rises to leaning height, or -1.
func _edge(feet: Vector3, way: Vector3) -> float:
	var s: float = 0.16
	while s < 0.50:
		if _tall(feet, way, s):
			var a: float = s - 0.05
			var b: float = s
			if _tall(feet, way, a):
				return -1.0
			for i: int in 5:
				var m: float = (a + b) * 0.5
				if _tall(feet, way, m):
					b = m
				else:
					a = m
			return b
		s += 0.05
	return -1.0

func _tall(feet: Vector3, way: Vector3, s: float) -> bool:
	return is_finite(probe.under(feet + way * s + Vector3.UP * (HIGH + 0.02), HIGH - LOW + 0.02))

# --- How much of it there is ---

## How far to the left along an edge she must go to find both her forearms a clear place on it, or INF.
func _room_for_arms(at: Vector3, left: Vector3, into: Vector3) -> float:
	for i: int in 15:
		var by: float = ceilf(i * 0.5) * 0.04 * (1.0 if i % 2 == 1 else -1.0)
		var clear: bool = true
		for s: int in range(-19, 20):
			var wide: float = absf(s * 0.015)
			# Her elbows are apart at the edge, or a little outside it, and her hands nearly meet beyond.
			for far: float in [-0.12, -0.05, 0.02, 0.08, 0.15, 0.22, 0.28]:
				if not clear or wide > (0.29 if far < 0.1 else 0.24 if far < 0.2 else 0.18) or (far < 0.0 and wide < 0.10):
					continue
				var over: float = probe.under(at + left * (by + s * 0.015) + into * far + Vector3.UP * 0.25, 0.37) - at.y
				clear = over < 0.012 and (far != 0.02 or wide > 0.26 or over > -0.015)
		if clear:
			return by
	return INF

## What she needs to know before she puts her weight on an edge: how high it is over her feet, how far it runs to her
## left and right as she faces it with nothing standing on it, and how far past it her head can go.
func _measure(r: Dictionary) -> void:
	var at: Vector3 = r["at"]
	var into: Vector3 = -(r["out"] as Vector3)
	var left: Vector3 = Vector3.UP.cross(into)
	var floor_: Dictionary = player._raycast(at - into * 0.36, at - into * 0.36 + Vector3.DOWN * 1.5)
	r["high"] = at.y - (floor_["position"] as Vector3).y if not floor_.is_empty() else 0.0
	var wide: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
	var back: float = 0.0 if r["kind"] == &"back" else minf(float(r["deep"]) * 0.5, 0.04)
	for k: int in 2:
		while wide[k] < 0.48:
			var level: bool = true
			for deep: float in [back, 0.055, minf(float(r["deep"]) * 0.8, 0.11), minf(float(r["deep"]) * 0.8, 0.15)] if r["kind"] != &"back" else [0.0]:
				var p: Vector3 = at + left * (wide[k] + 0.015) * (1.0 if k == 0 else -1.0) + into * deep
				level = level and absf(probe.under(p + Vector3.UP * 0.20, 0.26) - at.y) < (0.012 if r["kind"] != &"back" else 0.020)
			# The corner may be rounded off, but nothing may stand on it.
			var corner: Vector3 = at + left * (wide[k] + 0.015) * (1.0 if k == 0 else -1.0) + into * 0.008
			if not level or probe.under(corner + Vector3.UP * 0.20, 0.26) - at.y > 0.020:
				break
			wide[k] += 0.015
	r["prop"] = _room_for_arms(at, left, into)
	# Something standing up beside it, such as a post, that the side of her hand would meet.
	var beside: float = -0.12
	# Closely, for it may be no bigger than a cube of chalk.
	for s: int in range(-8, 9):
		for deep: float in [-0.04, -0.02, 0.0, 0.02, 0.04, 0.06]:
			if absi(s) < 2:
				continue
			beside = maxf(beside, probe.under(at + left * s * 0.015 + into * deep + Vector3.UP * 0.25, 0.37) - at.y)
	r["beside"] = beside
	# And whatever is where her elbow would be, on her own side of it: the next rail at a corner, the arm of a chair.
	var elbow: PackedFloat32Array = PackedFloat32Array([-0.12, -0.12])
	for k: int in 2:
		for s: float in [0.02, 0.08, 0.14, 0.20, 0.26]:
			for near: float in [0.0, 0.05, 0.11, 0.17, 0.23, 0.29]:
				elbow[k] = maxf(elbow[k], probe.under(at + left * s * (1.0 if k == 0 else -1.0) - into * near + Vector3.UP * 0.30, 0.42) - at.y)
		var beyond: Vector3 = at + left * 0.30 * (1.0 if k == 0 else -1.0) - into * 0.20 + Vector3.UP * 0.12
		if not probe.ray(at - into * 0.12 + Vector3.UP * 0.12, beyond).is_empty():
			elbow[k] = 1.0
	r["elbow_left"] = elbow[0]
	r["elbow_right"] = elbow[1]
	r["left"] = wide[0]
	r["right"] = wide[1]
	var room: float = 0.60
	for up: float in [1.20, 1.35, 1.50, 1.65]:
		for s: float in [-0.10, 0.0, 0.10]:
			var from: Vector3 = Vector3(at.x, at.y - float(r["high"]) + up, at.z) - into * 0.20 + left * s
			if from.y > at.y + 0.08:
				var hit: Dictionary = probe.ray(from, from + into * 0.80)
				if not hit.is_empty():
					room = minf(room, (hit["position"] as Vector3).distance_to(from) - 0.20)
	r["room"] = room
	# The shape of it under a hand laid across: level, falling away or with something in the way.
	var shape: PackedFloat32Array = PackedFloat32Array()
	for i: int in Contacts.SHAPE:
		var most: float = -0.12
		for s: float in [-0.03, 0.0, 0.03]:
			most = maxf(most, probe.under(at + into * (i - Contacts.SHAPE_AT) * Contacts.SHAPE_STEP + left * s + Vector3.UP * 0.15, 0.27) - at.y)
		shape.append(most)
	r["shape"] = shape

## Whether an upright is really there where a shoulder would meet it, and how far out it is at that height.
func _measure_jamb(j: Dictionary) -> void:
	var out_: Vector3 = j["out"]
	var most: float = INF
	for up: float in [1.05, 1.15, 1.25, 1.35]:
		var from: Vector3 = (j["at"] as Vector3) + Vector3.UP * up + out_ * 0.35
		var hit: Dictionary = probe.ray(from, from - out_ * 0.40)
		most = minf(most, 0.35 - (hit["position"] as Vector3).distance_to(from) if not hit.is_empty() else -1.0)
	j["face"] = most

# --- What was found ------------------------------------------------------------------

func _report() -> void:
	var tally: Dictionary = {}
	for r: Dictionary in out.rests:
		var name_: String = "%s %s" % [String(r["model"]).get_file().get_basename(), r["kind"]]
		tally[name_] = tally.get(name_, 0) + 1
	for h: Dictionary in out.holds:
		tally[String(h["kind"])] = tally.get(String(h["kind"]), 0) + 1
	var line: PackedStringArray = PackedStringArray()
	for k: String in tally:
		line.append("%s %d" % [k, tally[k]])
	line.sort()
	print("   ", ", ".join(line))
