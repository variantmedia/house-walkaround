class_name PersonShadow
extends Skeleton3D
## Casts her shadow for her. A lamp draws all its shadows again whenever anything that casts one moves, and nobody
## alive is ever quite still: she breathes. So what is seen of her casts nothing, and this unseen copy of her clothes
## and hair does, following only once she has really moved.

## What is big enough to matter. Eyes, lashes and the like are inside these.
const CASTS: PackedStringArray = ["Skin", "Jumper", "Jeans", "Boots", "Hair", "Scalp"]
## How far any part of her may go before the shadow follows: less than its soft edge. Her ponytail is never still.
const FAR: float = 0.005
const TAIL_FAR: float = 0.02

## How many times it has followed her, for tests.
var follows: int = 0
var jumper: MeshInstance3D

var _of: Skeleton3D
var _at: PackedVector3Array = PackedVector3Array()
var _now: PackedVector3Array = PackedVector3Array()
var _crown: Vector3 = Vector3.ZERO
var _head: int = 0
var _allowed: PackedFloat32Array = PackedFloat32Array()

func _init(of: Skeleton3D, meshes: Array[MeshInstance3D]) -> void:
	name = "Shadow"
	top_level = true
	_of = of
	for i: int in of.get_bone_count():
		add_bone(of.get_bone_name(i))
		set_bone_parent(i, of.get_bone_parent(i))
		set_bone_rest(i, of.get_bone_rest(i))
		_allowed.append(pow(TAIL_FAR if of.get_bone_name(i).begins_with("tail") else FAR, 2.0))
	_at.resize(of.get_bone_count())
	_now.resize(of.get_bone_count())
	_head = of.find_bone("head")
	for m: MeshInstance3D in meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not CASTS.has(String(m.name)):
			continue
		var c: MeshInstance3D = MeshInstance3D.new()
		c.name = String(m.name) + "Shadow"
		c.mesh = m.mesh
		c.skin = m.skin
		c.layers = m.layers
		c.custom_aabb = m.custom_aabb
		c.lod_bias = minf(m.lod_bias, 2.0)
		c.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		for i: int in m.mesh.get_surface_count():
			c.set_surface_override_material(i, m.get_active_material(i))
		add_child(c)
		c.skeleton = ^".."
		if m.name == &"Jumper":
			jumper = c

## The Simple version of her casts from her clothes alone, not from each strand.
func plain(on: bool) -> void:
	for c: Node in get_children():
		(c as MeshInstance3D).visible = not on or c.name != &"HairShadow"

## Once a frame, when her pose is settled.
func follow(body: PersonBody, figure: Transform3D) -> void:
	if not _has_moved(body, figure):
		return
	follows += 1
	_crown = figure * _crown_of(body)
	for i: int in body.pos.size():
		_at[i] = figure * _place(body, i)
	global_transform = _of.global_transform
	for i: int in get_bone_count():
		set_bone_pose(i, _of.get_bone_pose(i))

func _has_moved(body: PersonBody, figure: Transform3D) -> bool:
	if follows == 0 or (figure * _crown_of(body)).distance_squared_to(_crown) > FAR * FAR:
		return true
	for i: int in body.pos.size():
		if (figure * _place(body, i)).distance_squared_to(_at[i]) > _allowed[i]:
			return true
	return false

## The front of her hair, which a nod or a turn of the head carries furthest.
func _crown_of(body: PersonBody) -> Vector3:
	return body.pos[_head] + body.rot[_head] * Vector3(0.0, 0.16, 0.09)

## Where a joint is. Her ponytail swings by turning alone, so each of its joints is found from the one above.
func _place(body: PersonBody, i: int) -> Vector3:
	_now[i] = body.pos[i]
	if _allowed[i] > FAR * FAR:
		var up: int = body.parent[i]
		_now[i] = _now[up] + body.rot[up] * get_bone_rest(i).origin
	return _now[i]
