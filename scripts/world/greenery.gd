class_name Greenery
extends Node
## Moves every plant, indoors and out. Each has its own damped spring, stepped
## on the GPU, that leans in the travelling breeze and gives way to the player.
## A finer sheet around the player parts individual leaves.
## Who is touching what is also worked out here on the CPU, for sound and petals.

signal brushed(plant: int, kind: Kind, speed: float)

enum Kind { GRASS, FLOWER, SHRUB, FERN, ROSE, CLIMBER, TREE, FIR, HOUSE, HANGING }

const STRIDE: int = 16
const PER_ROW: int = 128
const SCENE_FLOATS: int = 512
const FIELD: int = 256
const FIELD_CELL: float = 0.04
const MAX_PUFFS: int = 8
const MAX_VENTS: int = 8
const GRID: float = 1.0

static var current: Greenery

@export var vegetation: Vegetation
@export var materials: Array[ShaderMaterial] = []
## The warm air above this stirs plants nearby.
@export var hearth: Vector3 = Vector3.ZERO

## Every plant, STRIDE numbers each, in the order shaders/plants/sway.glsl expects. Number 0 is nobody.
var table: PackedFloat32Array = PackedFloat32Array()
var count: int = 0
## Plants the player is pushing through at the moment, and how briskly.
var touching: PackedInt32Array = PackedInt32Array()
var pace: float = 0.0
var steps_run: int = 0
var state_texture: Texture2DRD = Texture2DRD.new()
var touch_texture: Texture2DRD = Texture2DRD.new()
var root_texture: ImageTexture

var _player: Player
var _rd: RenderingDevice
var _live: bool = false
var _owed: float = 0.0
var _time: float = 0.0
var _puffs: Array[Vector4] = []
var _feet: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
var _grid: Dictionary = {}
var _doors: Array[Node] = []
var _draught: Dictionary = {}
var _was: Vector2i = Vector2i(1 << 20, 1 << 20)
var _last: Vector3 = Vector3.INF
var _velocity: Vector3 = Vector3.ZERO
# Render thread only
var _own: Array[RID] = []
var _pipes: Array[RID] = []
var _scene_buffer: RID
var _sway_set: RID
var _touch_sets: Array[RID] = []
var _flip: int = 0
var _ready_on_gpu: bool = false

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null
		RenderingServer.global_shader_parameter_set(&"plants_live", 0.0)

func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_begin.call_deferred()

func _begin() -> void:
	table = vegetation.plants.duplicate() if vegetation != null else PackedFloat32Array()
	if table.size() < STRIDE:
		table.resize(STRIDE)
	for node: Node in get_tree().get_nodes_in_group(&"house_plants"):
		_adopt(node as HousePlant)
	@warning_ignore("integer_division")
	count = table.size() / STRIDE
	_plant_roots()
	_fill_grid()
	_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player != null:
		_player.landed.connect(func(speed: float) -> void: puff(_player.global_position, 1.1, clampf(speed * 0.45, 0.0, 3.0)))
		_player.splashed.connect(func(strength: float) -> void: puff(_player.global_position + Vector3.UP * 0.4, 1.7, strength * 2.0))
	_doors = get_tree().get_nodes_in_group(&"doors")
	set_physics_process(true)
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	RenderingServer.call_on_render_thread(_create.bind(table, count))
	for m: ShaderMaterial in materials:
		m.set_shader_parameter(&"plant_state", state_texture)
		m.set_shader_parameter(&"touch_field", touch_texture)
	RenderingServer.global_shader_parameter_set(&"plants_live", 1.0)
	_live = true
	set_process(true)

## Takes on a material that was not there at the start: see woods.gd.
func also(m: ShaderMaterial) -> void:
	if materials.has(m):
		return
	materials.append(m)
	# Before _begin has run there is nothing to give yet, and it will see to this one with the rest.
	if root_texture != null:
		m.set_shader_parameter(&"plant_roots", root_texture)
	if _live:
		m.set_shader_parameter(&"plant_state", state_texture)
		m.set_shader_parameter(&"touch_field", touch_texture)

## Gives a houseplant its number.
func _adopt(plant: HousePlant) -> void:
	var at: Vector3 = plant.root_point()
	@warning_ignore("integer_division")
	plant.number = table.size() / STRIDE
	var give: float = 0.45 if plant.hanging else 1.0
	table.append_array([at.x, at.y, at.z, plant.reach() * (-1.0 if plant.hanging else 1.0),
		plant.hz, plant.damping, clampf(0.16 / (plant.hz * plant.hz), 0.012, 0.22), plant.exposure,
		plant.spread, float(Kind.HANGING if plant.hanging else Kind.HOUSE), 0.5 if plant.hanging else 0.22, 1.0 - clampf(plant.exposure * 1.2, 0.0, 1.0),
		1.0 if plant.hanging else 1.5, plant.hz * 1.35, 4.2, give])
	for node: Node in plant.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).set_instance_shader_parameter(&"plant_id", float(plant.number))

func _plant_roots() -> void:
	var rows: int = ceili(float(count) / PER_ROW)
	var pixels: PackedFloat32Array = PackedFloat32Array()
	pixels.resize(PER_ROW * 2 * rows * 4)
	for i: int in count:
		for j: int in 4:
			pixels[i * 8 + j] = table[i * STRIDE + j] if j < 3 else absf(table[i * STRIDE + 3])
			pixels[i * 8 + 4 + j] = table[i * STRIDE + 12 + j]
	root_texture = ImageTexture.create_from_image(Image.create_from_data(PER_ROW * 2, rows, false, Image.FORMAT_RGBAF, pixels.to_byte_array()))
	for m: ShaderMaterial in materials:
		m.set_shader_parameter(&"plant_roots", root_texture)

func _fill_grid() -> void:
	for i: int in range(1, count):
		var k: int = i * STRIDE
		if absf(table[k + 3]) < 0.2 or kind_of(i) == Kind.TREE or kind_of(i) == Kind.FIR:
			continue
		var cell: Vector2i = Vector2i(floori(table[k] / GRID), floori(table[k + 2] / GRID))
		var here: PackedInt32Array = _grid.get(cell, PackedInt32Array())
		here.append(i)
		_grid[cell] = here

func kind_of(plant: int) -> Kind:
	return int(table[plant * STRIDE + 9]) as Kind

func root_of(plant: int) -> Vector3:
	var k: int = plant * STRIDE
	return Vector3(table[k], table[k + 1], table[k + 2])

## The tree standing at this spot, or 0.
func nearest_tree(at: Vector3) -> int:
	var best: int = 0
	var close: float = 1.5
	for i: int in range(1, count):
		if kind_of(i) != Kind.TREE:
			continue
		var d: float = Vector2(table[i * STRIDE] - at.x, table[i * STRIDE + 2] - at.z).length()
		if d < close:
			best = i
			close = d
	return best

func height_of(plant: int) -> float:
	return table[plant * STRIDE + 3]

## A burst of air: strength 1 rocks a flower, 3 flattens it.
func puff(at: Vector3, radius: float, strength: float) -> void:
	if _live and _puffs.size() < MAX_PUFFS * 2:
		_puffs.append(Vector4(at.x, at.y, at.z, radius))
		_puffs.append(Vector4(strength, 0.0, 0.0, 0.0))

## Pushes one plant, and nothing around it.
func knock(plant: int, way: Vector2, strength: float) -> void:
	if _live and _puffs.size() < MAX_PUFFS * 2:
		_puffs.append(Vector4(0.0, 0.0, 0.0, 1.0))
		_puffs.append(Vector4(strength, float(plant), way.x, way.y))

func _physics_process(delta: float) -> void:
	if _player == null:
		return
	var at: Vector3 = _player.global_position
	_velocity = (at - _last) / delta if _last.is_finite() and at.distance_to(_last) < 1.0 else Vector3.ZERO
	_last = at
	pace = Vector2(_velocity.x, _velocity.z).length()
	_find_touching(at)
	# Her own two feet: what is under one goes down as it lands, and is let go as it leaves.
	for i: int in 2:
		var foot: PersonGait.Foot = _player.person.gait.feet[i]
		var down: bool = _player.is_on_floor() and foot.planted and foot.step < 0.0 and foot.again < 0.0
		_feet[i] = Vector4(foot.ball.x, foot.ball.y, foot.ball.z, 1.0 if down else 0.0)

func _find_touching(at: Vector3) -> void:
	var now: PackedInt32Array = PackedInt32Array()
	var home: Vector2i = Vector2i(floori(at.x / GRID), floori(at.z / GRID))
	for x: int in range(home.x - 1, home.x + 2):
		for z: int in range(home.y - 1, home.y + 2):
			for i: int in _grid.get(Vector2i(x, z), PackedInt32Array()):
				var k: int = i * STRIDE
				var low: float = table[k + 1] + minf(table[k + 3], 0.0)
				if low > at.y + Player.STAND_HEIGHT or low + absf(table[k + 3]) < at.y + 0.05:
					continue
				if Vector2(table[k] - at.x, table[k + 2] - at.z).length() < table[k + 8] * 0.8 + Player.RADIUS:
					now.append(i)
					if not touching.has(i) and pace > 0.2:
						brushed.emit(i, kind_of(i), pace)
	touching = now

func _process(delta: float) -> void:
	_time += delta
	var step: float = 1.0 / 30.0 if int(Settings.graphics.get("plants", 1)) == 0 else 1.0 / 60.0
	# No more than two steps to catch up: a slow picture must not make the next one slower still.
	_owed = minf(_owed + delta, step * 2.5)
	var steps: int = int(_owed / step)
	if steps == 0:
		return
	_owed -= steps * step
	steps_run += steps
	var at: Vector3 = _player.global_position if _player != null else Vector3(0.0, -100.0, 0.0)
	var centre: Vector2i = Vector2i(floori(at.x / FIELD_CELL), floori(at.z / FIELD_CELL))
	var blow: Vector4 = Vector4.ZERO
	for i: int in range(0, _puffs.size(), 2):
		if _puffs[i + 1].y < 0.5:
			blow = Vector4(_puffs[i].x, _puffs[i].z, _puffs[i].w * 0.6, minf(_puffs[i + 1].x, 2.0))
	var touch: PackedByteArray = PackedFloat32Array([at.x, at.z, _velocity.x, _velocity.z]).to_byte_array()
	touch.append_array(PackedInt32Array([centre.x, centre.y, _was.x, _was.y]).to_byte_array())
	touch.append_array(PackedFloat32Array([blow.x, blow.y, blow.z, blow.w]).to_byte_array())
	touch.append_array(PackedInt32Array([FIELD]).to_byte_array())
	touch.append_array(PackedFloat32Array([FIELD_CELL, step, 1.0 if _player != null and _player.state_name() != &"SlideRiding" else 0.0]).to_byte_array())
	for k: int in 2:
		var hand: Vector4 = _hand(k, at)
		touch.append_array(PackedFloat32Array([hand.x, hand.y, hand.z, hand.w]).to_byte_array())
	_was = centre
	var vents: Array[Vector4] = _open_vents(at, delta)
	@warning_ignore("integer_division")
	var puffs: int = _puffs.size() / 2
	@warning_ignore("integer_division")
	RenderingServer.call_on_render_thread(_run.bind(_describe(at, vents), touch, steps, step, puffs, vents.size() / 2))
	_puffs.clear()
	RenderingServer.global_shader_parameter_set(&"plant_touch", Vector4(at.x, at.z, FIELD * FIELD_CELL, at.y))

## A hand of hers that is held out further than her body pushes: x, z, and how much of it counts.
func _hand(k: int, at: Vector3) -> Vector4:
	if _player == null or _player.person == null or not _player.person.visible:
		return Vector4.ZERO
	var where: Vector3 = _player.person.global_transform * _player.person.body.palm_of(k)
	return Vector4(where.x, where.z, smoothstep(0.30, 0.44, Vector2(where.x - at.x, where.z - at.z).length()), 0.0)

## Open doors nearest the player, and the fire.
func _open_vents(at: Vector3, delta: float) -> Array[Vector4]:
	var found: Array[Vector4] = [Vector4(hearth.x, hearth.y, hearth.z, 1.0), Vector4(0.0, 0.0, 0.30, 0.0)]
	for node: Node in _doors:
		var door: Door = node as Door
		_draught[door] = move_toward(_draught.get(door, 0.0), 1.0 if door.is_open else 0.0, delta * 0.8)
		if _draught[door] > 0.01 and found.size() < MAX_VENTS * 2 and door.global_position.distance_to(at) < 14.0:
			var way: Vector2 = Breeze.current.at(door.global_position) if Breeze.current != null else Vector2.ZERO
			found.append(Vector4(door.global_position.x, door.global_position.y + 1.0, door.global_position.z, _draught[door]))
			found.append(Vector4(way.normalized().x, way.normalized().y, way.length() * 1.2, 0.0))
	return found

func _describe(at: Vector3, vents: Array[Vector4]) -> PackedByteArray:
	var b: PackedFloat32Array = PackedFloat32Array([at.x, at.y, at.z, Player.STAND_HEIGHT, _velocity.x, _velocity.z, 0.0, Player.RADIUS])
	for foot: Vector4 in _feet:
		b.append_array([foot.x, foot.y, foot.z, foot.w])
	var breeze: Breeze = Breeze.current
	if breeze != null:
		b.append_array([breeze.origin.x, breeze.origin.z, breeze.way.x, breeze.way.y, Breeze.COUNT * 0.5 + breeze.phase, Breeze.RATE, Breeze.PACE, fmod(_time, 1000.0)])
	b.resize(24)
	for list: Array[Vector4] in [_puffs, vents]:
		var from: int = b.size()
		for v: Vector4 in list:
			b.append_array([v.x, v.y, v.z, v.w])
		b.resize(from + 64)
	if breeze != null:
		b.append_array(breeze.samples.to_byte_array().to_float32_array())
	b.resize(SCENE_FLOATS)
	return b.to_byte_array()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd != null:
		state_texture.texture_rd_rid = RID()
		touch_texture.texture_rd_rid = RID()
		RenderingServer.call_on_render_thread(WaterSim._free_all.bind(_rd, _own))

# --- Render thread ---------------------------------------------------------

func _keep(rid: RID) -> RID:
	_own.append(rid)
	return rid

func _texture(size: Vector2i) -> RID:
	var f: RDTextureFormat = RDTextureFormat.new()
	f.width = size.x
	f.height = size.y
	f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	var t: RID = _keep(_rd.texture_create(f, RDTextureView.new()))
	_rd.texture_clear(t, Color(0, 0, 0, 0), 0, 1, 0, 1)
	return t

func _uniform(type: RenderingDevice.UniformType, binding: int, id: RID) -> RDUniform:
	var u: RDUniform = RDUniform.new()
	u.uniform_type = type
	u.binding = binding
	u.add_id(id)
	return u

func _create(plants: PackedFloat32Array, total: int) -> void:
	var shaders: Array[RID] = []
	for file: String in ["sway", "touch"]:
		var shader: RID = _keep(_rd.shader_create_from_spirv((load("res://shaders/plants/%s.glsl" % file) as RDShaderFile).get_spirv()))
		shaders.append(shader)
		_pipes.append(_keep(_rd.compute_pipeline_create(shader)))
	var buffer: int = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	var image: int = RenderingDevice.UNIFORM_TYPE_IMAGE
	var state: RID = _texture(Vector2i(PER_ROW * 2, ceili(float(total) / PER_ROW)))
	var touch: RID = _texture(Vector2i(FIELD, FIELD))
	var blank: PackedByteArray = PackedByteArray()
	blank.resize(total * 32)
	var bytes: PackedByteArray = plants.to_byte_array()
	var states: RID = _keep(_rd.storage_buffer_create(blank.size(), blank))
	_scene_buffer = _keep(_rd.storage_buffer_create(SCENE_FLOATS * 4))
	_sway_set = _keep(_rd.uniform_set_create([
		_uniform(buffer, 0, _keep(_rd.storage_buffer_create(bytes.size(), bytes))), _uniform(buffer, 1, states),
		_uniform(buffer, 2, _scene_buffer), _uniform(image, 3, state)], shaders[0], 0))
	blank.resize(FIELD * FIELD * 16)
	blank.fill(0)
	var a: RID = _keep(_rd.storage_buffer_create(blank.size(), blank))
	var b: RID = _keep(_rd.storage_buffer_create(blank.size(), blank))
	for pair: Array in [[a, b], [b, a]]:
		_touch_sets.append(_keep(_rd.uniform_set_create([_uniform(buffer, 0, pair[0]), _uniform(buffer, 1, pair[1]), _uniform(image, 2, touch)], shaders[1], 0)))
	state_texture.texture_rd_rid = state
	touch_texture.texture_rd_rid = touch
	_ready_on_gpu = true

func _run(scene: PackedByteArray, touch: PackedByteArray, steps: int, step: float, puffs: int, vents: int) -> void:
	if not _ready_on_gpu:
		return
	_rd.buffer_update(_scene_buffer, 0, scene.size(), scene)
	var list: int = _rd.compute_list_begin()
	for i: int in steps:
		if i > 0:
			_rd.compute_list_add_barrier(list)
			# The sheet has only moved, and been blown on, once.
			for j: int in 2:
				touch.encode_s32(24 + j * 4, touch.decode_s32(16 + j * 4))
			touch.encode_float(44, 0.0)
		var c: PackedByteArray = PackedInt32Array([count, puffs, vents, 1 if i == 0 else 0, 1 if i == steps - 1 else 0]).to_byte_array()
		c.append_array(PackedFloat32Array([step, 0.0, 0.0]).to_byte_array())
		_rd.compute_list_bind_compute_pipeline(list, _pipes[0])
		_rd.compute_list_bind_uniform_set(list, _sway_set, 0)
		_rd.compute_list_set_push_constant(list, c, c.size())
		_rd.compute_list_dispatch(list, ceili(count / 64.0), 1, 1)
		_rd.compute_list_bind_compute_pipeline(list, _pipes[1])
		_rd.compute_list_bind_uniform_set(list, _touch_sets[_flip], 0)
		_rd.compute_list_set_push_constant(list, touch, touch.size())
		@warning_ignore("integer_division")
		_rd.compute_list_dispatch(list, FIELD / 8, FIELD / 8, 1)
		_flip = 1 - _flip
	_rd.compute_list_end()
