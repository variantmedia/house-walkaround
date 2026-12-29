class_name Sightlines
extends RefCounted
## From outside, the cottage's furniture is drawn only where one of its windows or doors lets it be seen.
##
## Godot's own test of what hides behind a wall works on a picture far too coarse for this: from the path the whole
## cottage is a few dots wide in it, so nothing behind the front wall was ever left out. This works from the openings
## themselves. From where the view is, a thing's box is thrown onto the wall an opening is in, and if it misses every
## opening there is no line of sight to it. The annex is open at the front and shows all it has.
##
## What can't be seen is moved to a layer that the game's camera leaves out, rather than hidden. The reflections of the
## rooms still have it in them, and the lamps still draw its shadow.

const UNSEEN: int = 1 << 19
## The layer of the furniture (see furnished.gd), and the layers that say what a thing is. Those above, which LightZones
## adds, say what lamps reach it: a thing left out keeps them, or the reflections would have it dark.
const INDOOR: int = 4
const KINDS: int = 0xff
## The cottage's outer walls, halfway through. Anything not wholly within them is always drawn.
const SHELL: AABB = AABB(Vector3(-4.08, -0.2, -6.83), Vector3(8.16, 7.6, 6.66))
## An opening in a wall.
class Opening:
	## Which way its wall faces: along x (0) or z (2), and to which side.
	var axis: int
	var side: float
	## Where the wall stands, and the opening's least and greatest place along it and up.
	var wall: float
	var from: Vector2
	var to: Vector2

	func _init(axis_: int, side_: float, wall_: float, from_: Vector2, to_: Vector2) -> void:
		axis = axis_
		side = side_
		wall = wall_
		from = from_
		to = to_

## The same as shell_mesh in tools/pipeline/assemble.py.
static var openings: Array[Opening] = [
	Opening.new(2, 1.0, -0.17, Vector2(-3.34, 1.41), Vector2(-1.66, 2.89)),
	Opening.new(2, 1.0, -0.17, Vector2(1.66, 1.41), Vector2(3.34, 2.89)),
	Opening.new(2, 1.0, -0.17, Vector2(-0.99, 4.28), Vector2(0.99, 6.84)),
	Opening.new(2, -1.0, -6.83, Vector2(-1.84, 1.60), Vector2(-0.46, 2.80)),
	Opening.new(0, 1.0, 4.08, Vector2(-6.44, 0.50), Vector2(-5.36, 2.70)),
	Opening.new(0, -1.0, -4.08, Vector2(-2.04, 1.40), Vector2(-0.76, 2.80)),
	Opening.new(0, -1.0, -4.08, Vector2(-4.04, 4.55), Vector2(-2.96, 5.85)),
]
## The front door, and its panes, which are all there is to see through while it is shut. From closer than this there are
## also the cracks between its planks.
const CRACKS: float = 7.0
static var doorway: Opening = Opening.new(2, 1.0, -0.17, Vector2(-0.67, 0.50), Vector2(0.67, 2.82))
static var panes: Opening = Opening.new(2, 1.0, -0.17, Vector2(-0.44, 1.70), Vector2(0.44, 2.56))
## The attic floor, and the stairwell in it: its least and greatest x and z.
const FLOOR: float = 3.42
const WELL: Rect2 = Rect2(-3.95, -6.65, 1.25, 5.90)
## The house itself, whose attic beams come out through the roof.
const ALWAYS: PackedStringArray = ["Structure"]
## Room to spare round an opening, and how far the view may move close to the house before it is worked out again. The
## first has to be the greater, so that a thing is there before it comes into sight.
const SPARE: float = 0.14
const MOVED: float = 0.10
## From far off a step changes what lines up by less: by its share of this, the depth of the house.
const DEEP: float = 6.7
## How far something in the house may sway or be pushed from where it was.
const STIRS: float = 0.05

## How many are left out just now, for tests.
var left_out: int = 0

var _things: Array[MeshInstance3D] = []
## Where each is in the lists.
var _place: Dictionary[MeshInstance3D, int] = {}
## Those that something else is drawn in place of, just now: see joined_up.gd.
var _stood_in: Dictionary[MeshInstance3D, bool] = {}
var _boxes: Array[AABB] = []
var _out: PackedByteArray = PackedByteArray()
var _was: Vector3 = Vector3.INF
var _door: Door
var _door_shut: bool = false

func gather(cottage: Node3D) -> void:
	_door = cottage.get_node_or_null(^"FrontDoor") as Door
	for n: Node in cottage.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = n as MeshInstance3D
		if ALWAYS.has(String(cottage.get_path_to(m).get_name(0))) or String(m.name).begins_with("Motes"):
			continue
		if m.layers & KINDS != INDOOR or m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var box: AABB = (cottage.global_transform.affine_inverse() * m.global_transform * m.get_aabb()).grow(STIRS)
		if SHELL.encloses(box):
			_place[m] = _things.size()
			_things.append(m)
			_boxes.append(box)
	_out.resize(_things.size())
	# The lamps go on lighting what is left out, for the reflections, and drawing its shadow.
	for n: Node in cottage.find_children("*", "Light3D", true, false):
		var lamp: Light3D = n as Light3D
		if lamp.light_cull_mask & INDOOR != 0:
			lamp.light_cull_mask |= UNSEEN
		if lamp.shadow_caster_mask & INDOOR != 0:
			lamp.shadow_caster_mask |= UNSEEN

## Just before each picture is drawn. at: where the view is, within the cottage's own space.
func update(at: Vector3) -> void:
	var shut: bool = _door != null and not _door.is_open and not _door.is_moving() and at.distance_to(_door.position) > CRACKS
	var off: float = at.distance_to(at.clamp(SHELL.position, SHELL.end))
	if _was.distance_to(at) < MOVED * (1.0 + off / DEEP) and shut == _door_shut:
		return
	_was = at
	_door_shut = shut
	var inside: bool = SHELL.grow(0.5).has_point(at)
	var facing: Array[Opening] = openings_toward(at, shut)
	left_out = 0
	for i: int in _things.size():
		var out: int = 0 if inside or seen_through(_boxes[i], at, facing) else 1
		left_out += out
		if out != _out[i]:
			_out[i] = out
			if is_instance_valid(_things[i]):
				_show(_things[i])

func _show(m: MeshInstance3D) -> void:
	RenderingServer.instance_set_layer_mask(m.get_instance(), unseen(m.layers) if _stood_in.has(m) or is_left_out(m) else m.layers)

## Something else is drawn in place of some things, or no longer is.
func stand_in(things: Array[MeshInstance3D], on: bool) -> void:
	for m: MeshInstance3D in things:
		if on:
			_stood_in[m] = true
		else:
			_stood_in.erase(m)
		_show(m)

## The layers of a thing while it is left out.
static func unseen(layers: int) -> int:
	return UNSEEN | (layers & ~KINDS)

## Whether a mesh is left out.
func is_left_out(m: MeshInstance3D) -> bool:
	return _place.has(m) and _out[_place[m]] == 1

## The openings whose outer side a place is on.
static func openings_toward(at: Vector3, door_shut: bool) -> Array[Opening]:
	var all: Array[Opening] = openings.duplicate()
	all.append(panes if door_shut else doorway)
	return all.filter(func(o: Opening) -> bool: return (at[o.axis] - o.wall) * o.side > 0.0)

## Whether a line can run from a place outside, through one of some openings, to a box within the walls.
static func seen_through(box: AABB, at: Vector3, through: Array[Opening]) -> bool:
	var least: Vector3 = box.position
	var most: Vector3 = box.end
	for o: Opening in through:
		# The box thrown onto the wall toward that place. How much smaller its near and its far side are there:
		var away: float = absf(at[o.axis] - o.wall)
		var one: float = absf(least[o.axis] - o.wall)
		var other: float = absf(most[o.axis] - o.wall)
		var near: float = away / (away + minf(one, other))
		var far: float = away / (away + maxf(one, other))
		var a: float = least.y - at.y
		if at.y + a * (near if a < 0.0 else far) > o.to.y + SPARE:
			continue
		a = most.y - at.y
		if at.y + a * (near if a > 0.0 else far) < o.from.y - SPARE:
			continue
		var along: int = 2 - o.axis
		var here: float = at[along]
		a = least[along] - here
		if here + a * (near if a < 0.0 else far) > o.to.x + SPARE:
			continue
		a = most[along] - here
		if here + a * (near if a > 0.0 else far) < o.from.x - SPARE:
			continue
		if _by_the_stairs(least, most, at, o):
			return true
	return false

## From a window of one storey to a thing on the other there is only the stairwell. True where that isn't in question.
static func _by_the_stairs(least: Vector3, most: Vector3, at: Vector3, o: Opening) -> bool:
	var high: bool = o.from.y > FLOOR
	if least.y <= FLOOR and most.y >= FLOOR or (least.y > FLOOR) == high:
		return true
	# The line would have to cross the floor on its way, so the place has to be on the window's side of it.
	if (at.y > FLOOR) != high:
		return false
	var away: float = absf(at.y - FLOOR)
	var near: float = away / (away + minf(absf(least.y - FLOOR), absf(most.y - FLOOR)))
	var far: float = away / (away + maxf(absf(least.y - FLOOR), absf(most.y - FLOOR)))
	var low: Vector2 = Vector2(least.x - at.x, least.z - at.z)
	var top: Vector2 = Vector2(most.x - at.x, most.z - at.z)
	return at.x + low.x * (near if low.x < 0.0 else far) <= WELL.end.x + SPARE and at.x + top.x * (near if top.x > 0.0 else far) >= WELL.position.x - SPARE \
		and at.z + low.y * (near if low.y < 0.0 else far) <= WELL.end.y + SPARE and at.z + top.y * (near if top.y > 0.0 else far) >= WELL.position.y - SPARE
