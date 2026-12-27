class_name GraphicsDirector
extends Node
## Applies the graphics settings to the environment, moon and lamps, and swaps
## to the underwater look when the camera goes below the surface.

@export var world_environment: WorldEnvironment
@export var moon: DirectionalLight3D
@export var underwater_environment: Environment

var _surface_environment: Environment
var _camera: Camera3D
var _under: bool = false
var _time: float = 0.0

func _ready() -> void:
	add_to_group(&"graphics_director")
	_surface_environment = world_environment.environment
	Settings.changed.connect(apply)
	apply()

func _process(delta: float) -> void:
	_time += delta
	RenderingServer.global_shader_parameter_set(&"game_time", _time)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	if camera != _camera:
		_camera = camera
		_under = false
	var water: WaterVolume = WaterVolume.find_at(get_tree(), camera.global_position, 0.0)
	var under: bool = water != null
	if under != _under:
		_under = under
		camera.environment = underwater_environment if under else null
		# Steam and spray are drawn over the water, so from below they would float in front of it.
		get_tree().set_group(&"above_water", &"visible", not under)
		var bus: int = AudioServer.get_bus_index(&"World")
		AudioServer.set_bus_effect_enabled(bus, 0, under)

func game_time() -> float:
	return _time

func apply() -> void:
	var g: Dictionary = Settings.graphics
	var forward: bool = RenderingServer.get_current_rendering_method() == "forward_plus"
	for env: Environment in [_surface_environment, underwater_environment]:
		env.ssao_enabled = g["ssao"] and forward
		env.ssr_enabled = g["ssr"] and forward
		env.glow_enabled = g["glow"]
	# Light spreading inside skin takes a pass of its own over the whole picture. Only she needs it.
	var skin: RenderingServer.SubSurfaceScatteringQuality = RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_DISABLED
	if int(g.get("person", 1)) != 0:
		skin = RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_MEDIUM if g["shadow_size"] >= 4096 else RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_LOW
	RenderingServer.sub_surface_scattering_set_quality(skin)
	_surface_environment.sdfgi_enabled = g["sdfgi"] and forward
	_surface_environment.volumetric_fog_enabled = g["volumetric_fog"] and forward
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if g["shadow_size"] >= 4096 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = g["shadow_distance"]
	RenderingServer.global_shader_parameter_set(&"water_quality", float(g["water"]))
	RenderingServer.global_shader_parameter_set(&"caustics_on", 1.0 if g["caustics"] else 0.0)
	var budget: int = g["lamp_shadows"]
	var lamps: Array[Node] = get_tree().get_nodes_in_group(&"shadow_lamp")
	lamps.sort_custom(func(a: Node, b: Node) -> bool: return a.get_meta(&"rank", 99) < b.get_meta(&"rank", 99))
	for i: int in lamps.size():
		(lamps[i] as Light3D).shadow_enabled = i < budget
