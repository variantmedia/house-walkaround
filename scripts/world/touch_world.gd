class_name TouchWorld
extends Node
## What her skin meets. Everything she can reach is solid here exactly as it is drawn, on a layer that nothing bumps into,
## so that her body can ask where a surface really is: see scripts/person/person_touch.gd.

const LAYER: int = 1 << 4
## The part of it that does not give at all: no cushion, blanket or rug.
const HARD: int = 1 << 5
## Blocks this near are ready before she moves. The others follow, a few triangles each frame.
const AT_ONCE: float = 5.0
const EACH_FRAME: int = 6000

static var current: TouchWorld

## True once all of it is there.
var ready_everywhere: bool = false

var _all: Touchable
var _space: RID
var _shapes: Array[Shape3D] = []
var _bodies: Dictionary[RID, bool] = {}
var _left: Array[Dictionary] = []
## Doors and such: {"node", "body", "at"}.
var _moving: Array[Dictionary] = []

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

func _ready() -> void:
	# Before her, or her hands would be where a door was.
	process_priority = -20
	if not ResourceLoader.exists(Touchable.PATH):
		return
	_all = load(Touchable.PATH) as Touchable
	_space = (get_parent() as Node3D).get_world_3d().space
	for one: Dictionary in _all.moving:
		var node: Node3D = get_parent().get_node_or_null(one["path"]) as Node3D
		if node != null:
			_moving.append({"node": node, "body": _add(one, node.global_transform), "at": node.global_transform})
	_left = _all.blocks.duplicate()
	var eye: Node3D = get_parent().get_node_or_null(^"Player") as Node3D
	be_ready(eye.global_position if eye != null else Vector3.ZERO)

func _process(_delta: float) -> void:
	for m: Dictionary in _moving:
		var at: Transform3D = (m["node"] as Node3D).get_global_transform_interpolated()
		if at != m["at"]:
			m["at"] = at
			PhysicsServer3D.body_set_state(m["body"], PhysicsServer3D.BODY_STATE_TRANSFORM, at)
	if _left.is_empty():
		return
	var made: int = 0
	while made < EACH_FRAME and not _left.is_empty():
		@warning_ignore("integer_division")
		made += (_left[-1]["faces"] as PackedVector3Array).size() / 3
		_add(_left.pop_back(), Transform3D.IDENTITY)
	ready_everywhere = _left.is_empty()

## Makes what is near a place solid at once, and puts the rest in order of how near it is. For when she is put somewhere.
func be_ready(at: Vector3) -> void:
	if _left.is_empty():
		return
	var off: Callable = func(b: Dictionary) -> float: return at.distance_to(at.clamp((b["box"] as AABB).position, (b["box"] as AABB).end))
	_left.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return off.call(a) > off.call(b))
	while not _left.is_empty() and off.call(_left[-1]) < AT_ONCE:
		_add(_left.pop_back(), Transform3D.IDENTITY)
	ready_everywhere = _left.is_empty()

## The bodies of doors and such, which swing by themselves.
func movers() -> Array[RID]:
	var out: Array[RID] = []
	for m: Dictionary in _moving:
		out.append(m["body"])
	return out

## Whether what a query met gives under her: cloth, padding, a rug.
func is_soft(met: RID) -> bool:
	return _bodies.get(met, false)

func _add(one: Dictionary, at: Transform3D) -> RID:
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(one["faces"])
	_shapes.append(shape)
	var body: RID = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_collision_layer(body, LAYER if one["soft"] else LAYER | HARD)
	PhysicsServer3D.body_set_collision_mask(body, 0)
	PhysicsServer3D.body_add_shape(body, shape.get_rid())
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, at)
	PhysicsServer3D.body_set_space(body, _space)
	_bodies[body] = one["soft"]
	return body

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for body: RID in _bodies:
			PhysicsServer3D.free_rid(body)
