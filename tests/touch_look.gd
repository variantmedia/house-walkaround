class_name TouchLook
extends Node
## Measures how far any part of her is in anything, vertex by vertex, against what is drawn and not what she bumps into.
## From inside each limb a ray goes out to its skin. If it meets the house on the way, that skin has gone through it.
## For touch_audit.gd, which goes looking all over the house, and test_touch.gd, which looks at a few places every time.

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
var tallies: Dictionary[String, Tally] = {}
var met: Dictionary[String, Vector2] = {}
var frames_seen: int = 0
var frames_bad: int = 0
var _args: PackedStringArray
var _picked: Dictionary[String, Array] = {}
var _space: PhysicsDirectSpaceState3D
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
## What she is doing, for what is written about it.
var _was: String = ""

func begin(in_world: Node3D) -> void:
	world = in_world
	p = world.get_node(^"Player") as Player
	her = p.person
	probe = MeshProbe.new(world)
	probe.nor = ["curtain", "leaf", "leaves", "house_soft", "house_hang", "planted", "stem", "fairy", "bulb"]
	add_child(probe)
	shape = PersonShape.new(her)
	_space = world.get_world_3d().direct_space_state
	_ray.collision_mask = MeshProbe.LAYER
	_ray.hit_back_faces = true
	for l: Array in LIMBS:
		tallies[l[0]] = Tally.new()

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

## Looks at all of her once. f: which frame it is, for what is written about it.
func see(f: int) -> void:
	frames_seen += 1
	var bad: bool = false
	for l: Array in LIMBS:
		bad = measure(l, tallies[l[0]], f) or bad
	frames_bad += 1 if bad else 0

## Looks at one part, and adds what it finds to a tally. Whether it is in something by more than 5 mm.
func measure(l: Array, t: Tally, f: int) -> bool:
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
	var bad: bool = deepest > 0.005 or through
	if bad:
		t.over_5 += 1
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
	return bad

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
