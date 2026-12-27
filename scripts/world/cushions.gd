class_name Cushions
extends Node
## Lets seats give under her. While she sits, the soft parts round her are told each frame where her hips, thighs and
## back are, and take her shape. When she gets up the dent stays, then fills out: quickly at first, then slowly.

## Most of a dent springs back at once; the rest takes its time, and a beanbag's longest.
const SPRINGS: float = 0.38
const QUICK: float = 0.9
const SLOW: float = 16.0
const SLOW_BEANS: float = 55.0

## How many dents can be there at once.
const MOST: int = 2
const NOWHERE: PackedVector4Array = [Vector4(0, -900, 0, 0.1), Vector4(0, -900, 0, 0.1), Vector4(0, -900, 0, 0.1), Vector4(0, -900, 0, 0.1), Vector4(0, -900, 0, 0.1)]

static var current: Cushions

const FINE: String = "res://models/person/cushions.res"

## The shape she left, or is leaving, in one seat.
class Dent:
	var seat: Vector3i
	var from: PackedVector4Array = PackedVector4Array()
	var to: PackedVector4Array = PackedVector4Array()
	var back: Vector3 = Vector3.BACK
	## How far it can go before she would be on the wood.
	var deep: float = 0.1
	## Seconds since she left it, or below 0 while she is there.
	var since: float = 0.0
	var slow: float = SLOW
	## The pieces of furniture round it.
	var nodes: Array[NodePath] = []

	func left() -> float:
		if from.is_empty():
			return 0.0
		return 1.0 if since <= 0.0 else SPRINGS * exp(-since / QUICK) + (1.0 - SPRINGS) * exp(-since / slow)

## One piece of furniture drawn finely in place of its own soft surfaces.
class Piece:
	var own: MeshInstance3D
	var drawn: MeshInstance3D
	var surfaces: PackedInt32Array
	var before: Array[Material] = []

var meshes: CushionMeshes
## The one she is in and those that are still filling out.
var dents: Array[Dent] = []
var pieces: Dictionary[NodePath, Piece] = {}
## Where she presses now: the ends of each part of her in the world, with its radius, and the way she leans back.
var now_from: PackedVector4Array = PackedVector4Array()
var now_to: PackedVector4Array = PackedVector4Array()
var back: Vector3 = Vector3.BACK
var deep: float = 0.1

var _materials: Dictionary[Material, ShaderMaterial] = {}
var _unseen: ShaderMaterial = ShaderMaterial.new()

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

func _ready() -> void:
	_unseen.shader = load("res://shaders/unseen.gdshader")
	if ResourceLoader.exists(FINE):
		meshes = load(FINE) as CushionMeshes
	set_process(false)

## She is on a seat, or getting on or off it. from and to: the ends of each part of her in the world, with its radius.
## way: which way the seat faces. how_deep: how far it can give. settled: this is how she really sits, so this is what the seat will remember.
func press(seat: Vector3, way: Vector3, from: PackedVector4Array, to: PackedVector4Array, how_deep: float, settled: bool) -> void:
	var d: Dent = _dent_in(seat, true)
	if d == null:
		return
	d.back = -way
	d.deep = how_deep
	d.since = 0.0
	if settled:
		d.from = from
		d.to = to
	now_from = from
	now_to = to
	back = -way
	deep = how_deep
	set_process(true)
	_tell()

## How much of a dent is left where she sat: 1 while she is there, 0 when it has filled out.
func left_in(seat: Vector3) -> float:
	var d: Dent = _dent_in(seat, false)
	return d.left() if d != null else 0.0

func _process(delta: float) -> void:
	for d: Dent in dents.duplicate():
		d.since += delta
		if d.since > 0.5 and d.left() < 0.02:
			dents.erase(d)
	# She has got up.
	if not now_from.is_empty() and dents.all(func(d: Dent) -> bool: return d.since > 0.1):
		now_from = PackedVector4Array()
		now_to = PackedVector4Array()
	_put_back()
	_tell()
	if dents.is_empty():
		set_process(false)

func _tell() -> void:
	var from: PackedVector4Array = PackedVector4Array()
	var to: PackedVector4Array = PackedVector4Array()
	var backs: PackedVector3Array = PackedVector3Array()
	var left: PackedFloat32Array = PackedFloat32Array()
	var deeps: PackedFloat32Array = PackedFloat32Array()
	for i: int in MOST:
		var there: bool = i < dents.size() and not dents[i].from.is_empty()
		from.append_array(dents[i].from if there else NOWHERE)
		to.append_array(dents[i].to if there else NOWHERE)
		backs.append(dents[i].back if there else Vector3.BACK)
		deeps.append(dents[i].deep if there else 0.1)
		left.append(dents[i].left() if there else 0.0)
	for m: ShaderMaterial in _materials.values():
		m.set_shader_parameter(&"now_from", now_from if not now_from.is_empty() else NOWHERE)
		m.set_shader_parameter(&"now_to", now_to if not now_to.is_empty() else NOWHERE)
		m.set_shader_parameter(&"now_back", back)
		m.set_shader_parameter(&"was_from", from)
		m.set_shader_parameter(&"was_to", to)
		m.set_shader_parameter(&"was_back", backs)
		m.set_shader_parameter(&"was", left)
		m.set_shader_parameter(&"was_deep", deeps)
		m.set_shader_parameter(&"now_deep", deep)

func _dent_in(seat: Vector3, make: bool) -> Dent:
	var key: Vector3i = _key(seat)
	for d: Dent in dents:
		if d.seat == key:
			return d
	if not make or meshes == null or not meshes.places.has(key):
		return null
	var d: Dent = Dent.new()
	d.seat = key
	for part: Dictionary in meshes.places[key]:
		var at: NodePath = part["node"]
		if String(at).contains("Beanbag"):
			d.slow = SLOW_BEANS
		if _draw(at, part):
			d.nodes.append(at)
	# Only so many are remembered: the oldest has nearly gone.
	while dents.size() >= MOST:
		dents.pop_front()
	dents.append(d)
	return d

## Draws the finely cut soft parts of a piece in place of the plain ones.
func _draw(at: NodePath, part: Dictionary) -> bool:
	if pieces.has(at):
		return true
	var p: Piece = Piece.new()
	p.own = get_parent().get_node_or_null(at) as MeshInstance3D
	var mesh: ArrayMesh = meshes.meshes.get(part["mesh"])
	if p.own == null or mesh == null:
		return false
	p.surfaces = part["surfaces"]
	p.drawn = MeshInstance3D.new()
	p.drawn.mesh = mesh
	p.drawn.layers = p.own.layers
	p.drawn.cast_shadow = p.own.cast_shadow
	p.drawn.gi_mode = p.own.gi_mode
	p.drawn.visibility_range_end = p.own.visibility_range_end
	for i: int in p.surfaces.size():
		var s: int = p.surfaces[i]
		p.drawn.set_surface_override_material(i, _soften(p.own.get_active_material(s) as BaseMaterial3D))
		p.before.append(p.own.get_surface_override_material(s))
		p.own.set_surface_override_material(s, _unseen)
	p.own.add_child(p.drawn)
	pieces[at] = p
	return true

## Gives back their own surfaces to those that have filled out.
func _put_back() -> void:
	for at: NodePath in pieces.keys():
		if dents.any(func(d: Dent) -> bool: return d.nodes.has(at)):
			continue
		var p: Piece = pieces[at]
		for i: int in p.surfaces.size():
			p.own.set_surface_override_material(p.surfaces[i], p.before[i])
		p.drawn.queue_free()
		pieces.erase(at)

func _key(seat: Vector3) -> Vector3i:
	var k: Vector3i = SeatShapes.key(seat)
	if meshes != null:
		for x: int in [0, -1, 1]:
			for y: int in [0, -1, 1]:
				for z: int in [0, -1, 1]:
					if meshes.places.has(k + Vector3i(x, y, z)):
						return k + Vector3i(x, y, z)
	return k

## The same cloth, in a material that can be dented.
func _soften(plain: BaseMaterial3D) -> ShaderMaterial:
	if _materials.has(plain):
		return _materials[plain]
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://shaders/soft_two_sided.gdshader" if plain.cull_mode == BaseMaterial3D.CULL_DISABLED else "res://shaders/soft.gdshader")
	m.set_shader_parameter(&"albedo_tex", plain.albedo_texture)
	m.set_shader_parameter(&"normal_tex", plain.normal_texture)
	m.set_shader_parameter(&"normal_scale", plain.normal_scale)
	var c: Color = plain.albedo_color
	m.set_shader_parameter(&"colour", Vector4(c.r, c.g, c.b, 1.0))
	m.set_shader_parameter(&"uv_scale", Vector2(plain.uv1_scale.x, plain.uv1_scale.y))
	m.set_shader_parameter(&"tinted", 1.0 if plain.vertex_color_use_as_albedo else 0.0)
	var axes: Array[Vector4] = [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0), Vector4(0, 0, 0, 1), Vector4(0.333, 0.333, 0.333, 0)]
	if plain is ORMMaterial3D:
		m.set_shader_parameter(&"orm_tex", plain.orm_texture)
		m.set_shader_parameter(&"rough_from", axes[1])
		m.set_shader_parameter(&"metal_from", axes[2])
		m.set_shader_parameter(&"metallic", 1.0)
		m.set_shader_parameter(&"shade", 1.0)
	else:
		m.set_shader_parameter(&"orm_tex", plain.roughness_texture)
		m.set_shader_parameter(&"roughness", plain.roughness)
		m.set_shader_parameter(&"metallic", plain.metallic)
		if plain.roughness_texture != null:
			m.set_shader_parameter(&"rough_from", axes[plain.roughness_texture_channel])
		if plain.metallic_texture != null:
			m.set_shader_parameter(&"metal_from", axes[plain.metallic_texture_channel])
		m.set_shader_parameter(&"shade", 1.0 if plain.ao_enabled else 0.0)
	_materials[plain] = m
	return m
