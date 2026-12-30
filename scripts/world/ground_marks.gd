class_name GroundMarks
extends MultiMeshInstance3D
## What her weight leaves in soft ground: the pile of a rug stays down where she trod and slowly comes back up, and
## leaves and grass keep the shape of a boot for a while. Hard floors show nothing: see wet_prints.gd for those.
##
## Like the wet prints these are a fixed number of flat pieces, the oldest used again, and their shader works out from
## the time each was made how much of it is left.

const MOST: int = 64
## How deep a boot goes in, how many seconds until it has gone, and how soft the edge of it is.
const GROUND: Dictionary[StringName, Vector3] = {
	&"rug": Vector3(0.55, 14.0, 1.0), &"grass": Vector3(0.75, 40.0, 0.6), &"leaves": Vector3(0.95, 90.0, 0.35), &"soil": Vector3(1.0, 150.0, 0.1),
}
const SOLE: Vector2 = Vector2(0.17, 0.31)

## What there is, newest last: {"at", "left", "on", "born", "lasts"}.
var laid: Array[Dictionary] = []

var _person: Person
var _player: Player
var _director: GraphicsDirector
var _next: int = 0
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
	if _player == null or _player.person == null or _director == null or TouchWorld.current == null:
		set_process(false)
		return
	_person = _player.person
	_ray.collision_mask = TouchWorld.LAYER
	_ray.hit_back_faces = true
	_person.foot_down.connect(_on_foot)

func _process(_delta: float) -> void:
	if visible and laid.all(func(m: Dictionary) -> bool: return _director.game_time() - (m["born"] as float) > (m["lasts"] as float)):
		visible = false
		laid.clear()
		multimesh.visible_instance_count = 0
		_next = 0

func _on_foot(where: Vector3, left: bool, pace: float) -> void:
	if _person.ghost > 0.98 and not _player.first_person():
		return
	var yaw: float = _person.foot_yaw(0 if left else 1)
	var way: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var middle: Vector3 = where - way * 0.056
	_ray.from = middle + Vector3.UP * 0.12
	_ray.to = middle + Vector3.DOWN * 0.12
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ray)
	var on: StringName = _made_of(hit, middle)
	if not GROUND.has(on):
		return
	var how: Vector3 = GROUND[on]
	var at: Vector3 = hit["position"] if not hit.is_empty() else middle
	var up: Vector3 = hit["normal"] if not hit.is_empty() else Vector3.UP
	if up.y < 0.8:
		return
	var i: int = _next
	_next = (_next + 1) % MOST
	var born: float = _director.game_time()
	var turned: Basis = Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw)
	multimesh.set_instance_transform(i, Transform3D(turned * Basis.from_scale(Vector3(SOLE.x, 1.0, SOLE.y)), at + up * 0.003))
	# Running, she comes down harder.
	multimesh.set_instance_custom_data(i, Color(born, minf(how.x * lerpf(0.85, 1.25, clampf(pace / 3.7, 0.0, 1.0)), 1.0), how.y, fposmod(at.x * 7.31 + at.z * 3.17, 1.0)))
	multimesh.set_instance_color(i, Color(how.z, 0.0, 0.0, 1.0 if left else -1.0))
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, i + 1)
	visible = true
	if laid.size() >= MOST:
		laid.pop_front()
	laid.append({"at": at, "left": left, "on": on, "born": born, "lasts": how.y})

## Rugs are what is soft indoors. Outdoors the ground itself knows.
func _made_of(hit: Dictionary, at: Vector3) -> StringName:
	if not hit.is_empty() and TouchWorld.current.is_soft(hit["rid"]):
		return &"rug"
	return _player.surface_below(at)
