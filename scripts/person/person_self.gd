class_name PersonSelf
extends RefCounted
## Her own body, for her hands and arms to feel. It is cut into convex pieces that follow her bones (body_shapes.gd) and
## stands in a space of its own, where there is nothing but her: nothing in the house can bump into it, and asking it
## costs next to nothing.

const TRUNK: int = 1
const HEAD: int = 2
const LEGS: int = 4
## For her left arm. Her right one's are the next bit up.
const UPPER: int = 8
const FORE: int = 32
const HAND: int = 128
const ARM: int = UPPER | FORE | HAND
const BODY: int = TRUNK | HEAD | LEGS

var space: PhysicsDirectSpaceState3D

var _body: PersonBody
var _space: RID
## For each bone that has any of her: its number, its body, and what it belongs to.
var _bones: PackedInt32Array = PackedInt32Array()
var _rids: Array[RID] = []
var _layers: PackedInt32Array = PackedInt32Array()
## Which of them are on the layers that were asked for.
var _on: Dictionary[int, PackedInt32Array] = {}
var _shapes: Array[ConvexPolygonShape3D] = []
## How the parts of her fingers lay in each hand when she was last drawn, by bone. Until they are closed again that is the best guess.
var _in_hand: Dictionary[int, Transform3D] = {}
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _figure: Transform3D

func _init(body: PersonBody) -> void:
	_body = body
	_space = PhysicsServer3D.space_create()
	PhysicsServer3D.space_set_active(_space, true)
	space = PhysicsServer3D.space_get_direct_state(_space)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# Its own functions can't be called any more by now.
		for r: RID in _rids:
			PhysicsServer3D.free_rid(r)
		PhysicsServer3D.free_rid(_space)

func _clear() -> void:
	for r: RID in _rids:
		PhysicsServer3D.free_rid(r)
	_rids.clear()
	_bones.clear()
	_layers.clear()
	_on.clear()
	_shapes.clear()

## Her pieces in what she wears: the finer clothes or the plain ones.
func dress(fine: bool) -> void:
	_clear()
	if not ResourceLoader.exists(BodyShapes.PATH):
		return
	var all: BodyShapes = load(BodyShapes.PATH) as BodyShapes
	for piece: Dictionary in all.fine if fine else all.plain:
		var bone: int = _body.id[piece["bone"]]
		var at: int = _bones.find(bone)
		if at < 0:
			at = _bones.size()
			_bones.append(bone)
			_layers.append(_layer_of(piece["bone"]))
			var rid: RID = PhysicsServer3D.body_create()
			PhysicsServer3D.body_set_mode(rid, PhysicsServer3D.BODY_MODE_STATIC)
			PhysicsServer3D.body_set_space(rid, _space)
			PhysicsServer3D.body_set_collision_layer(rid, _layers[at])
			_rids.append(rid)
		var shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		shape.points = piece["points"]
		shape.margin = 0.002
		_shapes.append(shape)
		PhysicsServer3D.body_add_shape(_rids[at], shape.get_rid())

static func _layer_of(bone: String) -> int:
	var right: int = 1 if bone.ends_with("_r") else 0
	if bone.begins_with("upperarm"):
		return UPPER << right
	if bone.begins_with("forearm"):
		return FORE << right
	for f: String in ["hand", "index", "middle", "ring", "little", "thumb"]:
		if bone.begins_with(f):
			return HAND << right
	if bone.begins_with("thigh") or bone.begins_with("calf"):
		return LEGS
	return HEAD if bone.begins_with("head") or bone.begins_with("neck") else TRUNK

## Puts her where her pose has her, or only the parts on some layers.
func place(figure: Transform3D, layers: int = 0xFFFF, closed: bool = false) -> void:
	_figure = figure
	_body.twist()
	var here: PackedInt32Array = _on.get(layers, PackedInt32Array())
	if here.is_empty():
		for i: int in _bones.size():
			if _layers[i] & layers != 0:
				here.append(i)
		_on[layers] = here
	var hands: Array[Transform3D] = []
	for h: StringName in [&"hand_l", &"hand_r"]:
		var b: int = _body.id[h]
		hands.append(Transform3D(Basis(_body.rot[b]), _body.pos[b]))
	for i: int in here:
		var b: int = _bones[i]
		var at: Transform3D = Transform3D(Basis(_body.rot[b]), _body.pos[b])
		if _layers[i] >= HAND:
			var from: Transform3D = hands[0 if _layers[i] == HAND else 1]
			if at.origin != from.origin:
				if closed:
					_in_hand[b] = from.affine_inverse() * at
				elif _in_hand.has(b):
					at = from * _in_hand[b]
		PhysicsServer3D.body_set_state(_rids[i], PhysicsServer3D.BODY_STATE_TRANSFORM, figure * at)

## Where a fingertip is, from the wrist, in the space of the hand, as the finger was last folded.
func fingertip(k: int, f: int) -> Vector3:
	var b: int = _body.finger_bone(k, f, 2)
	return _in_hand[b] * (_body.onward(k, f, 2) * PersonGrip.TIP[f]) if _in_hand.has(b) else _body.reach_way(k) * 0.14

## How far a point that is inside her has to go to be out, with a radius to spare, in the world. From deep inside, the
## nearest way out may be through her back; a hand belongs on the side it was meant to come to, so it goes straight out
## from the middle of that part of her. before: the joint before it, which is outside; k: whose arm it is.
func out_of(at: Vector3, r: float, before: Vector3, k: int) -> Vector3:
	var most: Vector3 = Vector3.ZERO
	for line: Array in [[&"pelvis", &"spine3", TRUNK], [&"spine3", &"neck", TRUNK], [&"neck2", &"head", HEAD], [&"thigh_l", &"calf_l", LEGS], [&"thigh_r", &"calf_r", LEGS],
			[&"upperarm_r", &"forearm_r", UPPER << 1] if k == 0 else [&"upperarm_l", &"forearm_l", UPPER]]:
		var a: Vector3 = _figure * _body.at(line[0])
		var b: Vector3 = _figure * _body.at(line[1])
		var middle: Vector3 = Geometry3D.get_closest_point_to_segment(at, a, b)
		var along: Vector3 = (b - a).normalized()
		var way: Vector3 = at - middle
		if way.length_squared() > 0.05:
			continue
		way -= along * way.dot(along)
		if line[2] >= LEGS:
			# The side her arm comes from.
			var arm: Vector3 = before - middle
			way = way.normalized() + (arm - along * arm.dot(along)).normalized() * 0.7
		elif way.length_squared() < 0.0004:
			way += _figure.basis.z * 0.02
		way = way.normalized()
		_ray.from = middle + way * 0.40
		_ray.to = at
		_ray.collision_mask = line[2]
		var hit: Dictionary = space.intersect_ray(_ray)
		if hit.is_empty():
			continue
		var n: Vector3 = hit["normal"]
		var deep: float = ((hit["position"] as Vector3) - at).dot(n)
		if deep > 0.004:
			var by: Vector3 = n * (deep + r)
			if by.length_squared() > most.length_squared():
				most = by
	return most
