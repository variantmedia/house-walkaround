class_name Contacts
extends Resource
## Where a person can take hold of the house or put her weight on it. Written by tools/bake_contacts.gd from
## what the pipeline says about its own models and from the finished furniture; never by hand.
##
## Everything lies on a real surface, and "out" points away from it.

## Handrails, as {points, out, size, sloped}: points every few centimetres along the top, in the world.
@export var rails: Array[Dictionary] = []
## Things a hand closes on, as {kind, owner, at, out, along, size}. In the space of the node at owner, a path
## from the world, because doors move. Kinds: knob, pull, bar and cup.
@export var holds: Array[Dictionary] = []
## Edges to lean on or rest a hand on, as {at, out, deep, kind, model}: out is level and points to where she
## stands, deep is how far the top goes back. Kinds: rail, edge (made to be leaned on) back (of a chair)
## and top (found by feel).
@export var rests: Array[Dictionary] = []
## Uprights to put a shoulder against, as {at, out}: at is on the floor beneath.
@export var jambs: Array[Dictionary] = []

var _cells: Dictionary = {}
var _mine: Dictionary = {}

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
