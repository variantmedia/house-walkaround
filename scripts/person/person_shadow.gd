class_name PersonShadow
extends Skeleton3D
## Casts her shadow for her. A lamp draws all its shadows again whenever anything that casts one moves, and nobody
## alive is ever quite still: she breathes. So what is seen of her casts nothing, and this unseen copy of her clothes
## and hair does, following only once she has really moved.

const FURNISHED: GDScript = preload("res://scripts/world/furnished.gd")
## What is big enough to matter. Eyes, lashes and the like are inside these.
## And how far off, in metres, the plainer version that casts for it may be. (Hair is all thin strips, so its number is large.)
const CASTS: Dictionary[String, float] = {"Skin": 0.005, "Jumper": 0.005, "Jeans": 0.005, "Boots": 0.005, "Scalp": 0.005, "Hair": 0.16}
## Made by tools/bake_shadows.gd.
const PATH: String = "res://models/person/shadow.res"
## The same for the finer version of her, whose clothes sit closer.
const FINE_PATH: String = "res://models/person/shadow_fine.res"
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

func _init(of: Skeleton3D, meshes: Array[MeshInstance3D], fine: bool = false) -> void:
	name = "Shadow"
	top_level = true
	_of = of
	for i: int in of.get_bone_count():
		add_bone(of.get_bone_name(i))
		set_bone_parent(i, of.get_bone_parent(i))
		set_bone_rest(i, of.get_bone_rest(i))
		# Her eyes are never still either, and they cast nothing.
		var far: float = INF if of.get_bone_name(i).begins_with("eye_") else (TAIL_FAR if of.get_bone_name(i).begins_with("tail") else FAR)
		_allowed.append(far * far)
	_at.resize(of.get_bone_count())
	_now.resize(of.get_bone_count())
	_head = of.find_bone("head")
	for m: MeshInstance3D in meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not CASTS.has(String(m.name)):
			continue
		var c: MeshInstance3D = MeshInstance3D.new()
		c.name = String(m.name) + "Shadow"
		# The lamps indoors cast shadows only of what is on the furniture's layer. The moon and the fires see the first.
		c.layers = m.layers | FURNISHED.INDOOR_LAYER
		c.custom_aabb = m.custom_aabb
		c.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(c)
		c.skeleton = ^".."
		if m.name == &"Jumper":
			jumper = c
	wear(meshes, fine)

## Casts for one version of her or the other.
func wear(meshes: Array[MeshInstance3D], fine: bool) -> void:
	# Before the build has made it, she casts from what is seen of her.
	var path: String = FINE_PATH if fine else PATH
	var plainer: MeshLibrary = load(path) as MeshLibrary if ResourceLoader.exists(path) else null
	for m: MeshInstance3D in meshes:
		var c: MeshInstance3D = get_node_or_null(String(m.name) + "Shadow") as MeshInstance3D
		if c == null:
			continue
		c.skin = m.skin
		c.mesh = m.mesh if plainer == null else plainer.get_item_mesh(plainer.find_item_by_name(m.name))
		for i: int in m.mesh.get_surface_count():
			c.set_surface_override_material(i, m.get_active_material(i))

## The Simple version of her casts from her clothes alone, not from each strand.
func plain(on: bool) -> void:
	for c: Node in get_children():
		(c as MeshInstance3D).visible = not on or c.name != &"HairShadow"

## Once a frame, when her pose is settled.
func follow(body: PersonBody, figure: Transform3D) -> void:
	if not _has_moved(body, figure):
		return
	follows += 1
	for i: int in body.pos.size():
		_at[i] = figure * _place(body, i)
	_crown = figure * _crown_of(body)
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

## Where a joint is, from the one above it, as the skeleton itself works it out: fingers and her ponytail are only turned.
func _place(body: PersonBody, i: int) -> Vector3:
	var up: int = body.parent[i]
	_now[i] = body.pos[i] if up < 0 else _now[up] + body.rot[up] * get_bone_rest(i).origin
	return _now[i]
