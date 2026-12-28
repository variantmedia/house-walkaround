extends Node
## Finds which seats have a tabletop she can reach, and the best clear place on it for a mug, a glass or a book.
## Writes models/person/things.res. Run after tools/bake_seats.tscn:
##   godot --headless --path . res://tools/bake_things.tscn

const OUT: String = "res://models/person/things.res"
## No further than this does she lean for a cup, in radians from upright.
const MOST: float = 1.01
## What is a table: only these, or she would be given a cup on a chair arm or a rug.
const TABLES: Dictionary[String, String] = {"bar.glb": "glass", "dining_terrace.glb": "wine", "table": "mug", "sideboard": "mug", "console": "mug"}
## Seats where there is a book instead, by the name of the place and the number of the seat.
const BOOKS: Dictionary[String, String] = {"Annex/Seat": "book_willows", "Annex/Seat2": "book_willows", "Annex/Seat5": "book_pride", "Cottage/Seat8": "book_april"}

var probe: MeshProbe
var her: Person
var _taken: Array[Vector3] = []
var _mugs: int = 0
var _why: String = ""

func _ready() -> void:
	Settings.persist = false
	InputRouter.simulated = true
	var world: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	# What the last bake put there is not in its own way.
	world.get_node(^"Things").free()
	add_child(world)
	await get_tree().physics_frame
	await get_tree().physics_frame
	her = (world.get_node(^"Player") as Player).person
	probe = MeshProbe.new(world)
	add_child(probe)
	var seats: Array[Node] = world.find_children("*", "Seat", true, false)
	for n: Node in seats:
		probe.feel(AABB((n as Seat).global_position - Vector3(1.4, 1.7, 1.4), Vector3(2.8, 2.6, 2.8)))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var out: ThingSpots = ThingSpots.new()
	# Those who have to be choosy go last: whoever reaches a place most easily gets it.
	var easy: Dictionary[Node, float] = {}
	for n: Node in seats:
		easy[n] = float(_look(n as Seat, "").get("cost", 9.0))
	_mugs = 0
	var order: Array[Node] = seats.duplicate()
	order.sort_custom(func(a: Node, b: Node) -> bool: return easy[a] < easy[b])
	for n: Node in order:
		var s: Seat = n as Seat
		var name_: String = "%s/%s" % [s.get_parent().name, s.name]
		var found: Dictionary = _look(s, BOOKS.get(name_, ""))
		if found.is_empty() and BOOKS.has(name_):
			found = _look(s, "")
		if found.is_empty():
			print("%s: nothing in reach, %s" % [name_, _why])
			continue
		found["over"] = _between(found["at"], her._fit(s), Transform3D(Basis(Vector3.UP, s.facing_yaw() + PI), her._fit(s)["spot"]))
		print("%s: %s, lean %.2f, %s hand, at %s on %s" % [name_, found["model"], found["lean"], ["left", "right"][found["hand"]], (found["at"] as Transform3D).origin.snappedf(0.01), found["on"]])
		if found["over"] > 0.05:
			print("   and %.1f cm of something in between" % (float(found["over"]) * 100.0))
		_taken.append(found["middle"])
		for extra: String in ["lean", "on", "middle", "cost"]:
			found.erase(extra)
		out.spots.append(found)
	var err: Error = ResourceSaver.save(out, OUT)
	print("things: %d of %d seats, %s" % [out.spots.size(), seats.size(), error_string(err)])
	get_tree().quit()

func _look(s: Seat, book: String) -> Dictionary:
	her._seat = s
	her._seat_yaw = s.facing_yaw()
	her._at = s.eye_position()
	var plan: Dictionary = her._fit(s)
	var frame: Transform3D = Transform3D(Basis(Vector3.UP, s.facing_yaw() + PI), plan["spot"])
	var hips: Vector3 = plan["hips"]
	var best: Dictionary = {}
	var nearest: float = INF
	_why = "no table"
	for ix: int in 45:
		for iz: int in 33:
			var off: Vector3 = Vector3(-1.10 + ix * 0.05, 0.0, -0.20 + iz * 0.05)
			if off.length() < 0.24 or atan2(absf(off.x), off.z) > 1.85 or (book != "" and off.x > -0.05):
				continue
			var k: int = 1 if off.x < 0.10 else 0
			var top: Vector3 = frame * (hips + off + Vector3.UP * 0.70)
			var y: float = probe.under(top, 1.2)
			var h: float = y - (frame * hips).y
			if not is_finite(y) or h < -0.35 or h > 0.42:
				continue
			var at: Vector3 = Vector3(top.x, y, top.z)
			var lean: float = _lean(off + Vector3.UP * (h + 0.06), k)
			# Easily, on the side of the hand that takes it, and not next to something she would knock.
			var cost: float = maxf(lean, 0.05) + 0.25 * absf(off.x - (0.22 if k == 0 else -0.22)) + (0.06 if k == 0 else 0.0)
			if lean > MOST and lean < nearest and _clear(at, frame.basis * off.normalized(), false):
				nearest = lean
				_why = "nearest %.2f at %s on %s" % [lean, off.snappedf(0.01), probe.model_of(probe.ray(top, top + Vector3.DOWN * 1.2)).get_file()]
			if lean > MOST or (not best.is_empty() and cost > float(best["cost"])):
				continue
			if _taken.any(func(t: Vector3) -> bool: return t.distance_to(at) < 0.24):
				continue
			var way: Vector3 = (frame.basis * (off - Vector3(0.165 if k == 0 else -0.165, 0.0, 0.0)) * Vector3(1.0, 0.0, 1.0)).normalized()
			if not _clear(at, way, book != ""):
				continue
			cost += 0.12 * _crowded(at)
			if not best.is_empty() and cost > float(best["cost"]):
				continue
			# Nor where it has to be lifted high over the arm of her chair.
			cost += 1.5 * maxf(_between(Transform3D(Basis.IDENTITY, at), plan, frame) - 0.12, 0.0)
			if not best.is_empty() and cost > float(best["cost"]):
				continue
			var hit: Dictionary = probe.ray(top, top + Vector3.DOWN * 1.2)
			var on: String = probe.model_of(hit).get_file()
			var kind: String = ""
			for t: String in TABLES:
				if on.contains(t) and kind == "":
					kind = TABLES[t]
			if kind == "":
				continue
			best = {"seat": SeatShapes.key(s.eye_position()), "model": kind, "hand": k, "lean": lean, "on": on, "middle": at, "cost": cost, "way": way}
	if best.is_empty():
		return best
	var toward: Vector3 = best["way"]
	best.erase("way")
	var middle: Vector3 = best["middle"]
	if book != "":
		# Its outer edge toward her, on two others so that there is room under it for her fingers.
		var yaw: float = atan2(toward.x, toward.z) - (PI * 0.5 - PersonThings.SKEW)
		var facts: Dictionary = Thing.BOOKS[StringName(book.get_slice("_", 1))]
		var turn: Basis = Basis(Vector3.UP, yaw)
		var out: Vector3 = toward * 0.035
		best["model"] = book
		best["under"] = Transform3D(Basis(Vector3.UP, yaw), middle + out)
		best["at"] = Transform3D(turn, middle - out * 0.6 + Vector3.UP * 0.0518 - turn * Vector3(-float(facts["d"]) * 0.5, 0.0, 0.0))
		return best
	var hand: int = best["hand"]
	var palm: Vector3 = PersonGrip.way_to(&"cup", hand, frame.basis.inverse() * -toward, Vector3.UP)[1]
	palm = frame.basis * palm
	if best["model"] == "mug":
		_mugs += 1
		best["model"] = "mug_red" if _mugs % 2 == 1 else "mug_green"
	# A mug and a tumbler stand on a slate. The handle is on the far side from her palm.
	best["at"] = Transform3D(Basis(Vector3.UP, atan2(palm.x, palm.z)), middle + Vector3.UP * (0.0055 if best["model"] != "wine" else 0.0002))
	return best

## How far above its foot the highest thing stands that it has to cross to get to her, such as the arm of her chair.
func _between(at: Transform3D, plan: Dictionary, frame: Transform3D) -> float:
	var lap: Vector3 = frame * ((plan["hips"] as Vector3) + Vector3(0.0, 0.0, 0.30))
	var way: Vector3 = (lap - at.origin) * Vector3(1.0, 0.0, 1.0)
	var side: Vector3 = way.normalized().cross(Vector3.UP) * 0.05
	var most: float = 0.0
	for i: int in range(3, 19):
		for j: int in 3:
			var p: Vector3 = at.origin + way * (i / 20.0) + side * (j - 1)
			var y: float = probe.under(p + Vector3.UP * 0.5, 0.5)
			if is_finite(y):
				most = maxf(most, y - at.origin.y)
	return most

## How far she bends at the hips before her arm is long enough.
func _lean(off: Vector3, k: int) -> float:
	var side: float = 1.0 if k == 0 else -1.0
	var way: Vector3 = Vector3(off.x, 0.0, maxf(off.z, 0.0)).normalized()
	var lean: float = -0.1
	while lean < MOST + 0.35:
		var shoulder: Vector3 = Vector3(side * 0.165, 0.0, 0.0) + (Vector3.UP * 0.47).rotated(Vector3.UP.cross(way), lean)
		if shoulder.distance_to(off) < her.body.arm_length + 0.05:
			break
		lean += 0.02
	return lean

## Whether it is flat and empty there.
func _clear(at: Vector3, way: Vector3, book: bool) -> bool:
	if not book:
		for i: int in 14:
			var a: float = TAU * i / 14.0
			if absf(probe.under(at + Vector3(cos(a), 0.0, sin(a)) * (0.060 if i % 2 == 0 else 0.036) + Vector3.UP * 0.5, 0.9) - at.y) > 0.006:
				return false
		return true
	var side: Vector3 = way.cross(Vector3.UP)
	for i: int in 5:
		for j: int in 7:
			var y: float = probe.under(at + way * (-0.058 + 0.037 * i) + side * (-0.105 + 0.035 * j) + Vector3.UP * 0.5, 0.9)
			if absf(y - at.y) > 0.006:
				return false
	return true

## How much stands close by: 0 to 1.
func _crowded(at: Vector3) -> float:
	var n: float = 0.0
	for i: int in 16:
		var a: float = TAU * i / 16.0
		if probe.under(at + Vector3(cos(a), 0.0, sin(a)) * 0.11 + Vector3.UP * 0.4, 0.8) > at.y + 0.03:
			n += 1.0
	return n / 16.0
