class_name MoonShadows
extends RefCounted
## Small things cast no shadow of the moon once they are far off. All the way to the end of its reach the moon drew a
## shadow for every lantern, pot and stepping stone, each a few dots across by then.

## A thing keeps its shadow as far off as this many times its own size.
const WORTH: float = 25.0
## And gets it back only this much nearer, so that it can't come and go where the two meet.
const BACK: float = 0.92
## Bigger than this and it always casts: trees, walls, the pool.
const BIG: float = 2.5
## How often it looks again, in seconds.
const EVERY: float = 0.25

## How many go without just now, for tests.
var without: int = 0

var _things: Array[GeometryInstance3D] = []
var _boxes: Array[AABB] = []
var _reach: PackedFloat32Array = PackedFloat32Array()
var _off: PackedByteArray = PackedByteArray()
var _next: float = 0.0
var _was: Vector3 = Vector3.INF

func gather(places: Array[Node], moon: DirectionalLight3D) -> void:
	for place: Node in places:
		for n: Node in place.find_children("*", "GeometryInstance3D", true, false):
			var g: GeometryInstance3D = n as GeometryInstance3D
			if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or g.layers & moon.shadow_caster_mask == 0:
				continue
			var size: float = size_of(g)
			if size > 0.0 and size < BIG:
				_things.append(g)
				_boxes.append(g.global_transform * g.get_aabb())
				_reach.append(size * WORTH)
	_off.resize(_things.size())

## How big one thing is, corner to corner: of many alike, a single one.
static func size_of(g: GeometryInstance3D) -> float:
	var box: AABB = AABB()
	if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
		box = (g as MeshInstance3D).mesh.get_aabb()
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null and (g as MultiMeshInstance3D).multimesh.mesh != null:
		box = (g as MultiMeshInstance3D).multimesh.mesh.get_aabb()
	return (g.global_transform.basis.get_scale().abs() * box.size).length()

func update(at: Vector3, delta: float) -> void:
	_next -= delta
	# Put somewhere else, it can't wait.
	if _next > 0.0 and _was.distance_to(at) < 3.0:
		return
	_next = EVERY
	_was = at
	without = 0
	for i: int in _things.size():
		var g: GeometryInstance3D = _things[i]
		if not is_instance_valid(g):
			continue
		var far: float = at.distance_to(at.clamp(_boxes[i].position, _boxes[i].end))
		var off: int = 1 if far > _reach[i] * (BACK if _off[i] == 1 else 1.0) else 0
		without += off
		if off != _off[i]:
			_off[i] = off
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if off == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
