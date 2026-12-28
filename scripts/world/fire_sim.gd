class_name FireSim
extends Node3D
## Solves a small wood fire on the GPU: gas, heat, oxygen, soot, airflow and the
## surface of the wood. Flames, smoke and embers all read the result. Without a
## rendering device (headless tests) it does nothing.

signal measured(heat: float, height: float, across: float, sites: PackedVector2Array)

const STEP: float = 1.0 / 60.0
const MAX_EVENTS: int = 32
const EVENT_FLOATS: int = 12
## Cell size in metres and pressure passes for each "fire" setting.
const DETAIL: Array[Vector2] = [Vector2(0.040, 10), Vector2(0.0325, 12), Vector2(0.025, 16), Vector2(0.020, 24)]
const PASSES: PackedStringArray = ["voxelize", "advect", "curl", "react", "wood", "divergence", "pressure", "project", "light", "show", "measure"]

@export var origin: Vector3 = Vector3(-0.02, 0.06, -0.8)
@export var extent: Vector3 = Vector3(1.2, 1.7, 1.6)
## Two entries for each log: one end and its radius, then the other.
@export var logs: PackedVector4Array = PackedVector4Array()
@export var materials: Array[ShaderMaterial] = []
@export var prewarm_steps: int = 260
## Height of the wall round an outdoor fire pit; 0 means a fireplace with a flue.
@export var rim: float = 0.0
## Nothing flames below the grate; only embers live there.
@export var grate: float = 0.0
## Height the flames usually reach.
@export var flame_top: float = 0.80
## Distance from the middle of a pit at which it burns only weakly.
@export var spread: float = 0.35

var fire_texture: Texture3DRD = Texture3DRD.new()
var wood_texture: Texture3DRD = Texture3DRD.new()
var flow_texture: Texture3DRD = Texture3DRD.new()
## Pull of the chimney; 1 is a good steady draw.
var draft: float = 1.0
## How much gas the wood gives off.
var heartiness: float = 1.0
## Up to 64 spots on the wood whose heat is reported back.
var sites: PackedVector4Array = PackedVector4Array():
	set(value):
		sites = value
		if _rd != null:
			RenderingServer.call_on_render_thread(_send_sites)
var running: bool = true
## Moves only every few frames when nobody is close.
var lazy: bool = false
## Wind in m/s along x and z, for a pit.
var wind: Vector2 = Vector2.ZERO
var steps_run: int = 0

var _rd: RenderingDevice
var _events: PackedFloat32Array = PackedFloat32Array()
var _owed: float = 0.0
var _time: float = 0.0
var _detail: int = -1
var _warm: int = 0
var _frame: int = 0
# Render thread only
var _own: Array[RID] = []
var _shader: Dictionary = {}
var _pipe: Dictionary = {}
var _sets: Dictionary = {}
var _cells: Vector3i
var _cell: float
var _flip: int = 0
var _event_buffer: RID
var _result_buffer: RID
var _site_buffer: RID
var _live: bool = false

func _ready() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		set_process(false)
		return
	Settings.changed.connect(_match_settings)
	_match_settings()

## True once the fire has built up and is worth looking at.
func is_ready() -> bool:
	return _rd != null and _warm <= 0 and steps_run > 0

func is_running() -> bool:
	return _rd != null and running

func _match_settings() -> void:
	var wanted: int = clampi(Settings.graphics.get("fire", 2), 0, 3)
	if wanted == _detail:
		return
	_detail = wanted
	var cell: float = DETAIL[wanted].x
	var cells: Vector3i = Vector3i((extent / cell).round())
	RenderingServer.call_on_render_thread(_create.bind(cells, cell))
	var into: Transform3D = Transform3D(Basis.from_scale(Vector3.ONE / (Vector3(cells) * cell)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -origin) * global_transform.affine_inverse()
	for m: ShaderMaterial in materials:
		m.set_shader_parameter(&"fire_tex", fire_texture)
		m.set_shader_parameter(&"wood_tex", wood_texture)
		m.set_shader_parameter(&"flow_tex", flow_texture)
		m.set_shader_parameter(&"fire_from_world", Projection(into))
		m.set_shader_parameter(&"fire_live", 1.0)
	_warm = prewarm_steps

## A burst of gas from a crack: `kick` in m/s, with extra gas and heat.
func burst(at: Vector3, radius: float, kick: Vector3, gas: float, heat: float) -> void:
	_event(at, radius, kick, 1.0, gas, heat)

## Air spinning into a gap along `axis`; call every frame while it lasts.
func whirl(at: Vector3, radius: float, axis: Vector3, oxygen: float, gas: float) -> void:
	_event(at, radius, axis, 2.0, oxygen, gas)

func _event(at: Vector3, radius: float, way: Vector3, type: float, x: float, y: float) -> void:
	if _rd != null and _events.size() < MAX_EVENTS * EVENT_FLOATS:
		_events.append_array([at.x, at.y, at.z, radius, way.x, way.y, way.z, type, x, y, 0.0, 0.0])

func _process(delta: float) -> void:
	if not running:
		_events.clear()
		return
	if lazy and Engine.get_process_frames() % 4 != 0:
		_events.clear()
		return
	# No more than two steps to catch up: a slow picture must not make the next one slower still.
	_owed = minf(_owed + delta, STEP * 2.5)
	var steps: int = int(_owed / STEP)
	_owed -= steps * STEP
	# Catch up in slices after a start, so nobody waits for the fire to light
	var extra: int = mini(_warm, 8)
	_warm -= extra
	steps += extra
	if steps == 0:
		return
	_time += steps * STEP
	steps_run += steps
	_frame += 1
	RenderingServer.call_on_render_thread(_run.bind(steps, _events, _time, draft, heartiness, DETAIL[_detail].y, _frame % 3 == 0))
	_events = PackedFloat32Array()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd != null:
		for t: Texture3DRD in [fire_texture, wood_texture, flow_texture]:
			t.texture_rd_rid = RID()
		RenderingServer.call_on_render_thread(_free_all.bind(_rd, _shader.values() + _own))

static func _free_all(rd: RenderingDevice, own: Array) -> void:
	for i: int in range(own.size() - 1, -1, -1):
		if (own[i] as RID).is_valid():
			rd.free_rid(own[i])

# --- Render thread ---------------------------------------------------------

func _keep(rid: RID) -> RID:
	_own.append(rid)
	return rid

func _volume(format: RenderingDevice.DataFormat = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, fill: Color = Color(0, 0, 0, 0)) -> RID:
	var f: RDTextureFormat = RDTextureFormat.new()
	f.texture_type = RenderingDevice.TEXTURE_TYPE_3D
	f.width = _cells.x
	f.height = _cells.y
	f.depth = _cells.z
	f.format = format
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	var t: RID = _keep(_rd.texture_create(f, RDTextureView.new()))
	_rd.texture_clear(t, fill, 0, 1, 0, 1)
	return t

func _make_set(pass_name: String, sampler: RID, sampled: Array[RID], images: Array[RID], buffers: Array[RID] = []) -> RID:
	var all: Array[RDUniform] = []
	for id: RID in sampled + images + buffers:
		var u: RDUniform = RDUniform.new()
		u.binding = all.size() + (1 if pass_name == "voxelize" else 0)
		if all.size() < sampled.size():
			u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
			u.add_id(sampler)
		elif all.size() < sampled.size() + images.size():
			u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		else:
			u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		u.add_id(id)
		all.append(u)
	return _keep(_rd.uniform_set_create(all, _shader[pass_name], 0))

func _create(cells: Vector3i, cell: float) -> void:
	_live = false
	if _shader.is_empty():
		var file: RDShaderFile = load("res://shaders/fire/combustion.glsl")
		for n: String in PASSES:
			_shader[n] = _rd.shader_create_from_spirv(file.get_spirv(n))
	var old: Array[RID] = _own
	_own = []
	_cells = cells
	_cell = cell
	for n: String in PASSES:
		_pipe[n] = _keep(_rd.compute_pipeline_create(_shader[n]))
	var state: RDSamplerState = RDSamplerState.new()
	state.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	state.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	var s: RID = _keep(_rd.sampler_create(state))
	var single: RenderingDevice.DataFormat = RenderingDevice.DATA_FORMAT_R32_SFLOAT
	var mask: RID = _volume()
	var v: Array[RID] = [_volume(), _volume(), _volume()]
	var g: Array[RID] = [_volume(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, Color(0, 0, 1, 0)), _volume(), _volume()]
	var w: Array[RID] = [_volume(), _volume()]
	var l: Array[RID] = [_volume(), _volume()]
	var q: Array[RID] = [_volume(single), _volume(single)]
	var curl: RID = _volume()
	var div: RID = _volume(single)
	var fire: RID = _volume()
	var bark: RID = _volume()
	var log_data: PackedByteArray = logs.to_byte_array()
	log_data.resize(16 * 32)
	var site_data: PackedByteArray = sites.to_byte_array()
	site_data.resize(64 * 16)
	_site_buffer = _keep(_rd.storage_buffer_create(site_data.size(), site_data))
	var log_buffer: RID = _keep(_rd.storage_buffer_create(log_data.size(), log_data))
	_event_buffer = _keep(_rd.storage_buffer_create(MAX_EVENTS * EVENT_FLOATS * 4))
	_result_buffer = _keep(_rd.storage_buffer_create(64 * 16))
	# Each pass has one set for even steps and one for odd; the three gas volumes take turns.
	_sets = {"voxelize": [_make_set("voxelize", s, [], [mask], [log_buffer])], "pressure": [], "advect": [], "react": [], "wood": [], "light": [], "show": [], "measure": []}
	_sets["curl"] = [_make_set("curl", s, [mask, v[1]], [curl])]
	_sets["divergence"] = [_make_set("divergence", s, [mask, v[2]], [div])]
	_sets["project"] = [_make_set("project", s, [mask, q[0], v[2]], [v[0]])]
	for i: int in 2:
		var now: RID = g[0] if i == 0 else g[2]
		var next: RID = g[2] if i == 0 else g[0]
		_sets["advect"].append(_make_set("advect", s, [mask, v[0], now], [v[1], g[1]]))
		_sets["react"].append(_make_set("react", s, [mask, v[0], v[1], now, g[1], w[i], curl], [v[2], next], [_event_buffer]))
		_sets["wood"].append(_make_set("wood", s, [mask, w[i], next, v[2]], [w[1 - i]]))
		_sets["light"].append(_make_set("light", s, [mask, l[i], next, w[1 - i]], [l[1 - i]]))
		_sets["show"].append(_make_set("show", s, [mask, next, v[2], l[1 - i], w[1 - i]], [fire, bark]))
		_sets["measure"].append(_make_set("measure", s, [mask, next, w[1 - i]], [], [_site_buffer, _result_buffer]))
		_sets["pressure"].append(_make_set("pressure", s, [mask, q[i], div], [q[1 - i]]))
	fire_texture.texture_rd_rid = fire
	wood_texture.texture_rd_rid = bark
	flow_texture.texture_rd_rid = v[0]
	_free_all(_rd, old)
	_flip = 0
	_dispatch("voxelize", 0, _constants(0.0, 0, 1.0, 1.0))
	_live = true

func _send_sites() -> void:
	if _live and not sites.is_empty():
		_rd.buffer_update(_site_buffer, 0, mini(sites.size(), 64) * 16, sites.to_byte_array())

func _constants(time: float, events: int, pull: float, hearty: float) -> PackedByteArray:
	var c: PackedByteArray = PackedFloat32Array([origin.x, origin.y, origin.z, _cell]).to_byte_array()
	c.append_array(PackedInt32Array([_cells.x, _cells.y, _cells.z, events]).to_byte_array())
	c.append_array(PackedFloat32Array([fmod(time, 600.0), STEP, pull, hearty, logs.size() / 2.0, rim, wind.x, wind.y, grate, flame_top, spread, 0.0]).to_byte_array())
	return c

func _dispatch(pass_name: String, which: int, constants: PackedByteArray) -> void:
	var list: int = _rd.compute_list_begin()
	_add(list, pass_name, which, constants)
	_rd.compute_list_end()

func _add(list: int, pass_name: String, which: int, constants: PackedByteArray) -> void:
	_rd.compute_list_bind_compute_pipeline(list, _pipe[pass_name])
	_rd.compute_list_bind_uniform_set(list, _sets[pass_name][which], 0)
	_rd.compute_list_set_push_constant(list, constants, constants.size())
	if pass_name == "measure":
		_rd.compute_list_dispatch(list, 1, 1, 1)
	else:
		_rd.compute_list_dispatch(list, ceili(_cells.x / 4.0), ceili(_cells.y / 4.0), ceili(_cells.z / 4.0))
	_rd.compute_list_add_barrier(list)

func _run(steps: int, events: PackedFloat32Array, time: float, pull: float, hearty: float, passes: int, measure: bool) -> void:
	if not _live:
		return
	if not events.is_empty():
		_rd.buffer_update(_event_buffer, 0, events.size() * 4, events.to_byte_array())
	@warning_ignore("integer_division")
	var count: int = events.size() / EVENT_FLOATS
	var list: int = _rd.compute_list_begin()
	for i: int in steps:
		# Bursts happen once; whatever is left of the frame runs without them
		var c: PackedByteArray = _constants(time - (steps - 1 - i) * STEP, count if i == 0 else 0, pull, hearty)
		_add(list, "advect", _flip, c)
		_add(list, "curl", 0, c)
		_add(list, "react", _flip, c)
		_add(list, "wood", _flip, c)
		_add(list, "divergence", 0, c)
		for j: int in passes:
			_add(list, "pressure", j % 2, c)
		_add(list, "project", 0, c)
		_add(list, "light", _flip, c)
		_flip = 1 - _flip
		if i == steps - 1:
			_add(list, "show", 1 - _flip, c)
			if measure:
				_add(list, "measure", 1 - _flip, c)
	_rd.compute_list_end()
	if measure:
		_rd.buffer_get_data_async(_result_buffer, _received)

func _received(bytes: PackedByteArray) -> void:
	_report.call_deferred(bytes.to_float32_array())

func _report(f: PackedFloat32Array) -> void:
	var heat: float = 0.0
	var high: float = 0.0
	var across: float = 0.0
	var states: PackedVector2Array = PackedVector2Array()
	@warning_ignore("integer_division")
	for i: int in f.size() / 4:
		states.append(Vector2(f[i * 4], f[i * 4 + 1]))
		heat += f[i * 4 + 2]
		high += f[i * 4 + 3]
		across += f[i * 4 + 2] * ((i + 0.5) / 64.0 - 0.5) * extent.z
	var share: float = maxf(heat, 1e-4)
	measured.emit(heat * extent.z / 64.0, high / share + origin.y, across / share, states)
