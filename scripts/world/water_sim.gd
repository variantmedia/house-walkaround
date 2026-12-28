class_name WaterSim
extends Node
## Simulates one body of water on the GPU: waves that bounce off the real walls,
## foam that drifts with the current, and the light focused onto the floor.
## Anything can disturb it with push(). Without a rendering device (headless
## tests) it does nothing, and the shaders fall back to calm water.

const STEP: float = 1.0 / 60.0
const MAX_PUSHES: int = 32
const PUSH_FLOATS: int = 8

@export var field: Texture2D
@export var origin: Vector2
@export var cells: Vector2i = Vector2i(512, 312)
@export var cell_size: float = 0.0275
@export var wave_speed: float = 1.05
@export var damping: float = 0.9965
@export var foam_life: float = 5.0
@export var swell: float = 1.0
@export var caustic_reach: float = 0.34
@export var caustic_scale: int = 2
## Shader materials that read this water, as water_surface or `prefix`_surface, _caustic, _field and _rect.
@export var materials: Array[ShaderMaterial] = []
@export var prefix: String = "water"
## Steady sources, two entries each: (x, z, half length, angle), (height, foam, radius, rate).
@export var sources: PackedVector4Array = PackedVector4Array()
@export var prewarm_steps: int = 300

var surface_texture: Texture2DRD = Texture2DRD.new()
var caustic_texture: Texture2DRD = Texture2DRD.new()
var steps_run: int = 0
## Stands still, while nobody can see it.
var resting: bool = false
## How often anything has touched this water. Counted even without a GPU.
var touches: int = 0

var _rd: RenderingDevice
var _pushes: PackedFloat32Array = PackedFloat32Array()
var _owed: float = 0.0
var _time: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
# Render thread only
var _own: Array[RID] = []
var _pipes: Array[RID] = []
var _step_sets: Array[RID] = []
var _compose_sets: Array[RID] = []
var _caustic_set: RID
var _buffer: RID
var _flip: int = 0
var _ready_on_gpu: bool = false

func _ready() -> void:
	_rng.seed = 7
	_rd = RenderingServer.get_rendering_device()
	if _rd == null or field == null:
		set_process(false)
		return
	RenderingServer.call_on_render_thread(_create)
	# Water surfaces read "water_*"; the tiles below tell pool from tub by prefix.
	for m: ShaderMaterial in materials:
		for p: String in ["water", prefix]:
			m.set_shader_parameter(p + "_surface", surface_texture)
			m.set_shader_parameter(p + "_caustic", caustic_texture)
			m.set_shader_parameter(p + "_field", field)
			m.set_shader_parameter(p + "_rect", Vector4(origin.x, origin.y, cells.x * cell_size, cells.y * cell_size))
			m.set_shader_parameter(p + "_live", 1.0)
	# Start with waves and foam already under way.
	_advance(prewarm_steps)

func is_running() -> bool:
	return _rd != null and is_processing()

## Presses on the water. height in metres (negative is a dip), speed in m/s.
func push(at: Vector2, radius: float, height: float, speed: float = 0.0, foam: float = 0.0) -> void:
	touches += 1
	if _rd == null or _pushes.size() >= MAX_PUSHES * PUSH_FLOATS:
		return
	_pushes.append_array([at.x, at.y, maxf(radius, cell_size * 1.6), height, speed, foam, 0.0, 0.0])

func _process(delta: float) -> void:
	if resting:
		_pushes.clear()
		return
	# No more than two steps to catch up: a slow picture must not make the next one slower still.
	_owed = minf(_owed + delta, STEP * 2.5)
	var steps: int = int(_owed / STEP)
	if steps > 0:
		_owed -= steps * STEP
		_advance(steps)

func _advance(steps: int) -> void:
	var batches: Array[PackedFloat32Array] = []
	for i: int in steps:
		_steady_sources()
		batches.append(_pushes)
		_pushes = PackedFloat32Array()
	steps_run += steps
	_time += steps * STEP
	var caustics: bool = Settings.graphics["caustics"]
	RenderingServer.call_on_render_thread(_run.bind(batches, _time, caustics))

## Falling water lands in lumps, never evenly, so each source throws random blows along its line.
func _steady_sources() -> void:
	for i: int in range(0, sources.size() - 1, 2):
		var a: Vector4 = sources[i]
		var b: Vector4 = sources[i + 1]
		var blows: float = b.w * STEP
		var count: int = int(blows) + (1 if _rng.randf() < fmod(blows, 1.0) else 0)
		for j: int in count:
			var along: float = _rng.randf_range(-1.0, 1.0) * a.z
			var across: float = _rng.randfn(0.0, b.z * 0.6)
			var at: Vector2 = Vector2(a.x, a.y) + Vector2(cos(a.w), sin(a.w)) * along + Vector2(-sin(a.w), cos(a.w)) * across
			push(at, b.z * _rng.randf_range(0.6, 1.3), b.x * _rng.randfn(0.0, 1.0), 0.0, b.y * _rng.randf())

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd != null:
		surface_texture.texture_rd_rid = RID()
		caustic_texture.texture_rd_rid = RID()
		RenderingServer.call_on_render_thread(_free_all.bind(_rd, _own))

static func _free_all(rd: RenderingDevice, own: Array[RID]) -> void:
	for i: int in range(own.size() - 1, -1, -1):
		if own[i].is_valid():
			rd.free_rid(own[i])

# --- Render thread ---------------------------------------------------------

func _texture(size: Vector2i) -> RID:
	var f: RDTextureFormat = RDTextureFormat.new()
	f.width = size.x
	f.height = size.y
	f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	var t: RID = _keep(_rd.texture_create(f, RDTextureView.new()))
	_rd.texture_clear(t, Color(0, 0, 0, 0), 0, 1, 0, 1)
	return t

func _keep(rid: RID) -> RID:
	_own.append(rid)
	return rid

func _uniform(type: RenderingDevice.UniformType, binding: int, ids: Array[RID]) -> RDUniform:
	var u: RDUniform = RDUniform.new()
	u.uniform_type = type
	u.binding = binding
	for id: RID in ids:
		u.add_id(id)
	return u

func _create() -> void:
	var shaders: Array[RID] = []
	for file: String in ["simulate", "compose", "caustics"]:
		var shader: RID = _keep(_rd.shader_create_from_spirv((load("res://shaders/water/%s.glsl" % file) as RDShaderFile).get_spirv()))
		shaders.append(shader)
		_pipes.append(_keep(_rd.compute_pipeline_create(shader)))
	var state: RDSamplerState = RDSamplerState.new()
	state.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	state.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	var sampler: RID = _keep(_rd.sampler_create(state))
	var a: RID = _texture(cells)
	var b: RID = _texture(cells)
	var surface: RID = _texture(cells)
	var caustic: RID = _texture(cells * caustic_scale)
	_rd.texture_clear(caustic, Color(1, 1, 1, 1), 0, 1, 0, 1)
	var walls: RID = RenderingServer.texture_get_rd_texture(field.get_rid())
	_buffer = _keep(_rd.storage_buffer_create(MAX_PUSHES * PUSH_FLOATS * 4))
	var sampled: int = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	var image: int = RenderingDevice.UNIFORM_TYPE_IMAGE
	for pair: Array in [[a, b], [b, a]]:
		_step_sets.append(_keep(_rd.uniform_set_create([
			_uniform(sampled, 0, [sampler, pair[0]]), _uniform(image, 1, [pair[1]]),
			_uniform(sampled, 2, [sampler, walls]), _uniform(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 3, [_buffer])], shaders[0], 0)))
		# After stepping a -> b the newest state is b.
		_compose_sets.append(_keep(_rd.uniform_set_create([
			_uniform(sampled, 0, [sampler, pair[1]]), _uniform(image, 1, [surface]), _uniform(sampled, 2, [sampler, walls])], shaders[1], 0)))
	_caustic_set = _keep(_rd.uniform_set_create([_uniform(sampled, 0, [sampler, surface]), _uniform(image, 1, [caustic])], shaders[2], 0))
	surface_texture.texture_rd_rid = surface
	caustic_texture.texture_rd_rid = caustic
	_ready_on_gpu = true

func _dispatch(pipe: int, uniform_set: RID, constants: PackedByteArray, size: Vector2i) -> void:
	var list: int = _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, _pipes[pipe])
	_rd.compute_list_bind_uniform_set(list, uniform_set, 0)
	_rd.compute_list_set_push_constant(list, constants, constants.size())
	_rd.compute_list_dispatch(list, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
	_rd.compute_list_end()

func _run(batches: Array[PackedFloat32Array], time: float, caustics: bool) -> void:
	if not _ready_on_gpu:
		return
	for i: int in batches.size():
		var batch: PackedFloat32Array = batches[i]
		@warning_ignore("integer_division")
		var count: int = batch.size() / PUSH_FLOATS
		if count > 0:
			_rd.buffer_update(_buffer, 0, batch.size() * 4, batch.to_byte_array())
		var c: PackedByteArray = PackedFloat32Array([origin.x, origin.y, cell_size, STEP, wave_speed, damping, foam_life, 0.0, fmod(time - (batches.size() - i) * STEP, 1000.0), 0.0, 0.0, 0.0]).to_byte_array()
		c.encode_s32(28, count)
		_dispatch(0, _step_sets[_flip], c, cells)
		_flip = 1 - _flip
	_dispatch(1, _compose_sets[1 - _flip], PackedFloat32Array([origin.x, origin.y, cell_size, time, swell, 0.0, 0.0, 0.0]).to_byte_array(), cells)
	if caustics:
		_dispatch(2, _caustic_set, PackedFloat32Array([origin.x, origin.y, cell_size, caustic_reach]).to_byte_array(), cells * caustic_scale)
