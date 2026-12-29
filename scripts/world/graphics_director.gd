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
var _air: Vector2 = Vector2.ZERO
var _finish: Finish = Finish.new()
var woods: Woods = Woods.new()
var sightlines: Sightlines
var joined: JoinedUp = JoinedUp.new()
var _probes: Dictionary[ReflectionProbe, ReflectionProbe.AmbientMode] = {}
var _lamps: Dictionary[OmniLight3D, float] = {}

## How quickly the light of a shaded lamp falls off close to it. 1 is a bare bulb.
const SHADED: float = 0.45
## How wide a shade is, on High only: the shadow of a chair leg starts sharp and blurs away from it.
const WIDE: float = 0.07

## The air on Balanced and High: how thick the haze is, and how far it takes the colour of the sky.
const HAZE: Vector2 = Vector2(0.0028, 0.55)

## How bright the picture is, and which lamps cast shadows.
@onready var eyes: Eyes = Eyes.new(get_tree())

func _ready() -> void:
	add_to_group(&"graphics_director")
	_surface_environment = world_environment.environment
	Settings.changed.connect(apply)
	RenderingServer.frame_pre_draw.connect(_before_drawing)
	apply()

func _process(delta: float) -> void:
	_time += delta
	RenderingServer.global_shader_parameter_set(&"game_time", _time)
	eyes.update(get_tree().get_first_node_in_group(&"player") as Player, delta)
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

## Leaves out what can't be seen, and draws what never moves in a few large pieces. The view has moved for the last time by now, so even as it jumps
## somewhere else nothing is missing from the first picture.
func _before_drawing() -> void:
	if not is_inside_tree():
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var cottage: Node3D = get_parent().get_node_or_null(^"Cottage") as Node3D
	if sightlines == null:
		sightlines = Sightlines.new()
		if cottage != null:
			sightlines.gather(cottage)
		joined.start(get_parent() as Node3D, sightlines, not forward())
		joined.dress(_finish)
	# Everything to be seen has one of these.
	camera.cull_mask = camera.cull_mask & Sightlines.KINDS | JoinedUp.FAR
	var at: Vector3 = camera.get_camera_transform().origin
	if cottage != null:
		sightlines.update(cottage.to_local(at))
	joined.update(at)

func game_time() -> float:
	return _time

func forward() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"

func apply() -> void:
	var g: Dictionary = Settings.graphics
	var full: bool = forward()
	for env: Environment in [_surface_environment, underwater_environment]:
		env.ssao_enabled = g["ssao"] and full
		env.ssr_enabled = g["ssr"] and full
		env.glow_enabled = g["glow"]
	# Light spreading inside skin takes a pass of its own over the whole picture. Only she needs it.
	var skin: RenderingServer.SubSurfaceScatteringQuality = RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_DISABLED
	if int(g.get("person", 1)) != 0:
		skin = RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_MEDIUM if g["shadow_size"] >= 4096 else RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_LOW
	RenderingServer.sub_surface_scattering_set_quality(skin)
	var bounced: bool = g["sdfgi"] and full
	_surface_environment.sdfgi_enabled = bounced
	_surface_environment.ssil_enabled = g.get("ssil", false) and full
	_even_light(not bounced)
	# The woods and hills take more of the colour of the sky the further off they are.
	if _air == Vector2.ZERO:
		_air = Vector2(_surface_environment.fog_density, _surface_environment.fog_aerial_perspective)
	var air: Vector2 = HAZE if int(g.get("person", 1)) != 0 else _air
	_surface_environment.fog_density = air.x
	_surface_environment.fog_aerial_perspective = air.y
	_surface_environment.volumetric_fog_enabled = g["volumetric_fog"] and full
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if g["shadow_size"] >= 4096 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = g["shadow_distance"]
	RenderingServer.global_shader_parameter_set(&"water_quality", float(g["water"]))
	RenderingServer.global_shader_parameter_set(&"caustics_on", 1.0 if g["caustics"] else 0.0)
	# Which lamps cast shadows goes by where she is: see eyes.gd.
	eyes.again()
	_soften_lamps(int(g.get("person", 1)) != 0, WIDE if g["shadow_size"] >= 4096 and full else 0.0)
	_finish.put_on(get_tree().root, int(g.get("person", 1)) != 0 and full)
	joined.dress(_finish)
	woods.put_on(get_tree().root, int(g.get("person", 1)) != 0 and full)
	# After Vegetation has set the ranges for this view distance, whichever of the two hears of the change first.
	woods.reach.call_deferred(float(g["view_distance"]))

## Without bounced light each room has one flat tint, which its reflection probe gives it. With it that tint would cover
## the bounce up entirely, so the probes keep to reflections.
func _even_light(on: bool) -> void:
	if _probes.is_empty():
		for n: Node in get_tree().root.find_children("*", "ReflectionProbe", true, false):
			_probes[n as ReflectionProbe] = (n as ReflectionProbe).ambient_mode
	for r: ReflectionProbe in _probes:
		if is_instance_valid(r):
			r.ambient_mode = _probes[r] if on else ReflectionProbe.AMBIENT_DISABLED

## A bare point of light a hand's width from a wall burns a white spot there. A shade spreads it: less strong close to,
## the same a metre away. Performance and Mobile keep the lamps they had.
func _soften_lamps(soft: bool, wide: float) -> void:
	if _lamps.is_empty():
		for n: Node in get_tree().root.find_children("*", "Area3D", true, false):
			if n is Lamp:
				var l: OmniLight3D = n.get_node_or_null((n as Lamp).light_path) as OmniLight3D
				if l != null:
					_lamps[l] = l.omni_attenuation
	for l: OmniLight3D in _lamps:
		if is_instance_valid(l):
			l.omni_attenuation = SHADED if soft else _lamps[l]
			l.light_size = wide
