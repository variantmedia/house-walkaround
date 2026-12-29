class_name Contacts
extends Resource
## Where a person can take hold of the house or put her weight on it. Written by tools/bake_contacts.gd from
## what the pipeline says about its own models and from the finished furniture; never by hand.
##
## Everything lies on a real surface, and "out" points away from it.

const SHAPE: int = 18
const SHAPE_AT: int = 5
const SHAPE_STEP: float = 0.02
const PATH: String = "res://models/person/contacts.res"

## Handrails, as {points, out, size, sloped}: points every few centimetres along the top, in the world.
@export var rails: Array[Dictionary] = []
## Things a hand closes on, as {kind, owner, at, out, along, size}. In the space of the node at owner, a path
## from the world, because doors move. Kinds: knob, pull, bar and cup.
@export var holds: Array[Dictionary] = []
## Edges to lean on or rest a hand on, as {at, out, deep, kind, model}: out is level and points to where she
## stands, deep is how far the top goes back. Kinds: rail, edge (made to be leaned on) back (of a chair)
## and top (found by feel). Also high: over her feet; left and right: how far it runs clear each way as she faces it;
## prop: how far to her left along it her forearms would have a clear place, or INF; beside: how high anything next to it stands over it, and elbow_left and elbow_right the same for where her elbow would
## be; room: how far past the edge her head can go; and shape: the height of it every SHAPE_STEP across, from
## just on her side of the edge; the edge itself is number SHAPE_AT.
@export var rests: Array[Dictionary] = []
## Uprights to put a shoulder against, as {at, out, face}: at is on the floor beneath, face is how far out the surface
## is at her shoulder, or below -0.5 if there is none.
@export var jambs: Array[Dictionary] = []

## Stairs, as {edges, wide}: the front of each tread at the middle, from the bottom up. What you walk on is a ramp;
## this is where the wood is.
@export var flights: Array[Dictionary] = []

var _cells: Dictionary = {}
var _mine: Dictionary = {}

static func of_house() -> Contacts:
	return load(PATH) as Contacts

## The hold of a thing that someone at from would take, as {node, at, out, along, size, kind}, or empty.
static func hold_on(thing: Node3D, from: Vector3) -> Dictionary:
	# The house may be a part of something larger, such as a test or a neighborhood.
	var world: Node = thing.get_parent()
	while world != null and of_house().holds_of(thing, world).is_empty():
		world = world.get_parent()
	if world == null:
		return {}
	var best: Dictionary = {}
	var least: float = INF
	for h: Dictionary in of_house().holds_of(thing, world):
		var n: Node3D = world.get_node_or_null(NodePath(String(h["owner"]))) as Node3D
		if n == null:
			continue
		var to: Vector3 = from - n.global_transform * (h["at"] as Vector3)
		to.y = 0.0
		# On her own side of a door.
		var d: float = to.length() + (3.0 if h["kind"] == &"knob" and (n.global_basis * (h["out"] as Vector3)).dot(to) < 0.0 else 0.0)
		if d < least:
			least = d
			best = h.duplicate()
			best["node"] = n
	return best

## The middle of a held thing in the world, wherever it has moved to.
static func middle_of(hold: Dictionary) -> Vector3:
	return (hold["node"] as Node3D).global_transform * ((hold["at"] as Vector3) - (hold["out"] as Vector3) * (hold["size"] as float) * 0.5)

## Puts a rest in the lookup, a metre to a cell.
func file(i: int) -> void:
	var c: Vector3i = Vector3i((rests[i]["at"] as Vector3).floor())
	# A plain array: a packed one inside a dictionary is copied, and what is added to it is lost.
	(_cells.get_or_add(c, []) as Array).append(i)

## What there is to lean on around a place, by index into rests.
func rests_near(at: Vector3, reach: float) -> PackedInt32Array:
	if _cells.is_empty():
		for i: int in rests.size():
			file(i)
	var found: PackedInt32Array = PackedInt32Array()
	var lo: Vector3i = Vector3i((at - Vector3.ONE * reach).floor())
	var hi: Vector3i = Vector3i((at + Vector3.ONE * reach).floor())
	for x: int in range(lo.x, hi.x + 1):
		for y: int in range(lo.y, hi.y + 1):
			for z: int in range(lo.z, hi.z + 1):
				for i: int in _cells.get(Vector3i(x, y, z), []):
					if (rests[i]["at"] as Vector3).distance_to(at) < reach:
						found.append(i)
	return found

## Where a place is on a flight of stairs: how many treads up from the front of the first, or INF. near: roughly how high.
## past: how many treads beyond either end still count.
func _up_flight(f: Dictionary, at: Vector3, near: float, past: float = 0.5) -> float:
	var edges: PackedVector3Array = f["edges"]
	if near < edges[0].y - 0.7 or near > edges[-1].y + 0.6:
		return INF
	var run: Vector3 = (edges[-1] - edges[0]) * Vector3(1.0, 0.0, 1.0)
	var way: Vector3 = run.normalized()
	var off: Vector3 = (at - edges[0]) * Vector3(1.0, 0.0, 1.0)
	var s: float = off.dot(way) / run.length() * (edges.size() - 1)
	if s < -past or s > edges.size() - 1 + past or absf(off.dot(Vector3.UP.cross(way))) > (f["wide"] as float) * 0.5 + 0.05:
		return INF
	var high: float = edges[clampi(floori(s), 0, edges.size() - 1)].y
	return s if absf(high - near) < 0.75 else INF

## The height of the tread at a place, or INF if there is none.
func tread_at(at: Vector3, near: float) -> float:
	for f: Dictionary in flights:
		var s: float = _up_flight(f, at, near)
		if s >= 0.0 and is_finite(s):
			var edges: PackedVector3Array = f["edges"]
			return edges[mini(floori(s), edges.size() - 1)].y
	return INF

## True on the short stretch in front of the first tread, where what she walks on already rises but the floor does not.
func before_flight(at: Vector3, near: float) -> bool:
	for f: Dictionary in flights:
		if _up_flight(f, at, near, 1.0) < 0.0:
			return true
	return false

## How deep the treads are of the stairs that a walk this way is on or about to take, or 0. A foot can still be on
## the stairs when the rest of her has left them.
func treads_ahead(at: Vector3, near: float, way: Vector3) -> float:
	for f: Dictionary in flights:
		for d: float in [0.0, 0.25, 0.5, -0.25, -0.45]:
			if is_finite(_up_flight(f, at + way * d, near)):
				var edges: PackedVector3Array = f["edges"]
				var run: Vector3 = (edges[-1] - edges[0]) * Vector3(1.0, 0.0, 1.0)
				if absf(run.normalized().dot(way)) > 0.7:
					return run.length() / (edges.size() - 1)
	return 0.0

## The even slope that a body follows up the treads, half a riser under their edges, or INF. It runs on level a little
## way past both ends: whoever walks on the ramp is lifted by it before she gets there.
func climb_at(at: Vector3, near: float) -> float:
	for f: Dictionary in flights:
		var s: float = _up_flight(f, at, near, 2.5)
		if is_finite(s):
			var edges: PackedVector3Array = f["edges"]
			return edges[0].y + clampf(s - 0.5, -1.0, edges.size() - 1.0) * (edges[-1].y - edges[0].y) / (edges.size() - 1)
	return INF

## Everything to hold on to that belongs to a thing: a door has a knob on each side.
func holds_of(thing: Node, world: Node) -> Array[Dictionary]:
	var key: String = String(world.get_path_to(thing))
	if not _mine.has(key):
		var list: Array[Dictionary] = []
		for h: Dictionary in holds:
			if String(h["owner"]) == key or String(h["owner"]).begins_with(key + "/"):
				list.append(h)
		_mine[key] = list
	return _mine[key]

## The nearest point on any handrail, as {rail, at, along, i}, or empty.
func rail_near(at: Vector3, reach: float) -> Dictionary:
	var best: Dictionary = {}
	for r: int in rails.size():
		var points: PackedVector3Array = rails[r]["points"]
		for i: int in points.size() - 1:
			if absf(points[i].x - at.x) > reach + 0.2 or absf(points[i].z - at.z) > reach + 0.2:
				continue
			var p: Vector3 = Geometry3D.get_closest_point_to_segment(at, points[i], points[i + 1])
			var d: float = p.distance_to(at)
			if d < reach:
				reach = d
				best = {"rail": r, "at": p, "along": (points[i + 1] - points[i]).normalized(), "i": i}
	return best
