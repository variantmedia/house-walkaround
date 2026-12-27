class_name WetPrints
extends MultiMeshInstance3D
## The marks she leaves with wet boots: the sole of each foot where it came down, turned as it was, fainter with every
## step as the water runs out of them, and a small pool where she stands and drips. They dry from the edges in.
##
## Every mark is one of a fixed number of flat pieces drawn together, the oldest used again. Once laid, a mark is left
## alone: the shader works out from the time it was made how dry it is.

const MOST: int = 128
## How much of what is on her soles each step leaves behind.
const LEAVES: float = 0.045
## Water still running down her keeps them wet.
const DRIPS_ABOVE: float = 0.55
## Seconds until the wettest mark has gone, on stone in the open. Wood keeps it longer, a fire takes it sooner.
const LASTS: float = 75.0
const LASTS_ON: Dictionary[StringName, float] = {&"stone": 1.0, &"tile": 1.15, &"wood": 1.3}
## The middle of the sole, from her ankle, and its size with room round it.
const SOLE: Vector2 = Vector2(0.15, 0.29)

## How wet her soles are: 1 straight out of the water.
var soles: float = 0.0
## What each piece is, newest last: {"at", "left", "wet", "born", "lasts", "yaw"}. For tests and the overlay.
var laid: Array[Dictionary] = []

var _person: Person
var _player: Player
var _director: GraphicsDirector
var _next: int = 0
var _stood: float = 0.0
var _pool: int = -1
var _pool_size: float = 0.0
var _pool_born: float = 0.0
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()

func _ready() -> void:
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	visible = false
	_find.call_deferred()

func _find() -> void:
	_player = get_tree().get_first_node_in_group(&"player") as Player
	_director = get_tree().get_first_node_in_group(&"graphics_director") as GraphicsDirector
	if _player == null or _player.person == null or _director == null:
		set_process(false)
		return
	_person = _player.person
	_ray.collision_mask = 1
	_ray.exclude = [_player.get_rid()]
	_person.foot_down.connect(_on_foot)

func _process(delta: float) -> void:
	if _person.soak >= 1.0:
		soles = 1.0
	elif _person.soak > DRIPS_ABOVE and _person.soak_line > 0.25:
		soles = maxf(soles, (_person.soak - DRIPS_ABOVE) / (1.0 - DRIPS_ABOVE) * 0.75)
	elif _person.soak <= 0.0:
		soles = 0.0
	_stand(delta)
	# Nothing to draw once the last of them has dried.
	if visible and (laid.is_empty() or laid.all(func(m: Dictionary) -> bool: return _director.game_time() - (m["born"] as float) > (m["lasts"] as float))):
		visible = false
		laid.clear()
		multimesh.visible_instance_count = 0
		_next = 0
		_pool = -1

func _on_foot(where: Vector3, left: bool, _pace: float) -> void:
	if soles < 0.04 or _person.ghost > 0.98 and not _player.first_person():
		return
	var yaw: float = _person.foot_yaw(0 if left else 1)
	var on: StringName = _floor(where)
	if on != &"":
		var way: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
		# A foot on the edge of a step has nothing under one end of it.
		var toe: float = 0.0 if _height(where + way * 0.050) > where.y - 0.03 else 1.0
		var heel: float = 0.0 if _height(where - way * 0.150) > where.y - 0.03 else 1.0
		_lay(where - way * 0.056, yaw, SOLE, soles, on, Color(toe, heel, 0.0, 1.0 if left else -1.0), left)
	soles *= 1.0 - LEAVES * (1.0 if on != &"" else 1.6)

## Standing and dripping, she makes a small pool.
func _stand(delta: float) -> void:
	var still: bool = _person.mode == Person.Mode.GROUND and _person.speed_now() < 0.12 and _person.soak > 0.72 and _person.soak < 1.0 and _person.soak_line > 0.25
	if not still:
		_stood = 0.0
		_pool = -1
		return
	_stood += delta
	if _stood < 0.8:
		return
	if _pool < 0:
		var at: Vector3 = _person.position_now()
		var on: StringName = _floor(at)
		if on == &"":
			_stood = 0.0
			return
		_pool_size = 0.18
		_pool = _lay(at, _person.facing, Vector2.ONE * _pool_size, 1.0, on, Color(0.0, 0.0, 1.0, 0.0), false)
		_pool_born = _director.game_time()
	elif _pool_size < 0.62:
		_pool_size += delta * 0.045
		var t: Transform3D = multimesh.get_instance_transform(_pool)
		multimesh.set_instance_transform(_pool, Transform3D(Basis(Vector3.UP, _person.facing).scaled(Vector3(_pool_size, 1.0, _pool_size)), t.origin))

func _lay(at: Vector3, yaw: float, size: Vector2, wet: float, on: StringName, kind: Color, left: bool) -> int:
	var i: int = _next
	_next = (_next + 1) % MOST
	var lasts: float = LASTS * (LASTS_ON[on] as float) * lerpf(0.35, 1.0, wet) * lerpf(1.0, 0.4, _person.warmth)
	var born: float = _director.game_time()
	multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(size.x, 1.0, size.y)), at + Vector3.UP * 0.003))
	multimesh.set_instance_custom_data(i, Color(born, wet, lasts, fposmod(at.x * 7.31 + at.z * 3.17, 1.0)))
	multimesh.set_instance_color(i, kind)
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, i + 1)
	visible = true
	if laid.size() >= MOST:
		laid.pop_front()
	laid.append({"at": at, "left": left, "wet": wet, "born": born, "lasts": lasts, "yaw": yaw, "pool": kind.b > 0.5})
	return i

## What the floor is made of there, or "" if it would not show a mark: grass, soil, a rug, water.
func _floor(at: Vector3) -> StringName:
	var on: StringName = _player.surface_below(at)
	return on if LASTS_ON.has(on) else &""

func _height(at: Vector3) -> float:
	_ray.from = at + Vector3.UP * 0.12
	_ray.to = at + Vector3.DOWN * 0.12
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ray)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF
