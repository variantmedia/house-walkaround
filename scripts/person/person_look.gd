class_name PersonLook
extends RefCounted
## Which version of her is drawn. There are two on one skeleton: the plain one, for Performance and Mobile, and the
## finer one, for Balanced and High. Their parts have the same names, so one takes the other's place while she stands
## there, and only the one in use is kept in memory.
##
## It also watches how large her head is in the picture, and leaves out what couldn't be seen.

const PLAIN: String = "res://models/person/person.glb"
## Made by tools/pipeline/person/build_fine.py. Without it she is the plain one everywhere.
const FINE: String = "res://models/person/person_fine.glb"
## From crown to chin, in metres.
const HEAD: float = 0.24
## Single hairs are drawn while her head is this many dots tall. The second is where they go again, so that they never flicker.
const STRANDS: Vector2 = Vector2(46.0, 38.0)
## From this size every lock of her hair keeps its full shape.
const CLOSE: Vector2 = Vector2(150.0, 125.0)

var meshes: Array[MeshInstance3D] = []
var fine: bool = false
## How tall her head is in the picture, in dots.
var tall: float = 0.0
var strands: bool = true
var close: bool = true

var _parts: Dictionary[StringName, MeshInstance3D] = {}

func _init(figure: Node) -> void:
	for n: Node in figure.find_children("*", "MeshInstance3D", true, false):
		_add(n as MeshInstance3D)

func _add(m: MeshInstance3D) -> void:
	meshes.append(m)
	_parts[m.name] = m
	# Her pose reaches well outside the resting figure.
	m.custom_aabb = AABB(Vector3(-1.3, -0.6, -1.3), Vector3(2.6, 3.0, 2.6))
	m.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC

## Puts on one version or the other. True if that changed anything.
func wear(finer: bool) -> bool:
	if finer == fine or not ResourceLoader.exists(FINE):
		return false
	fine = finer
	var model: Node = (load(FINE if finer else PLAIN) as PackedScene).instantiate()
	var worn: Dictionary[StringName, bool] = {}
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var from: MeshInstance3D = n as MeshInstance3D
		if not _parts.has(from.name):
			var beside: MeshInstance3D = meshes[0]
			var extra: MeshInstance3D = MeshInstance3D.new()
			extra.name = from.name
			beside.get_parent().add_child(extra)
			extra.skeleton = beside.skeleton
			extra.layers = beside.layers
			extra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_add(extra)
		_parts[from.name].skin = from.skin
		_parts[from.name].mesh = from.mesh
		worn[from.name] = true
	for part: StringName in _parts:
		if not worn.has(part):
			_parts[part].mesh = null
	model.free()
	settle()
	return true

## How much each part may be simplified. Hair and lashes are all thin strips, which simplifying soon spoils.
func settle() -> void:
	for m: MeshInstance3D in meshes:
		if m.name in [&"Hair", &"Lash", &"Strands"]:
			m.lod_bias = (6.0 if close or m.name != &"Hair" else 3.0) if fine else 6.0
		else:
			m.lod_bias = 1.0

## Should this part be drawn at all?
func shows(m: MeshInstance3D) -> bool:
	return m.mesh != null and (strands or m.name != &"Strands") and (fine or m.name != &"Tear")

## Once a frame: how large she is in the picture. It goes by the lens as well as by how far off she is.
func measure(head: Vector3, camera: Camera3D) -> void:
	if camera == null or not fine:
		return
	var view: Viewport = camera.get_viewport()
	var far: float = maxf((head - camera.global_position).dot(-camera.global_basis.z), 0.05)
	tall = HEAD / (2.0 * far * tan(deg_to_rad(camera.fov) * 0.5)) * view.get_visible_rect().size.y * view.scaling_3d_scale
	strands = tall > (STRANDS.y if strands else STRANDS.x)
	var near: bool = tall > (CLOSE.y if close else CLOSE.x)
	if near != close:
		close = near
		settle()
