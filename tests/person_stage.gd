extends Node3D
## A small bare room for looking at the person closely, without loading the house.
## godot --path . res://tests/person_stage.tscn -- out=/tmp/p cam=NAME:x,y,z:x,y,z:FOV ...
## light=studio, or the light that reaches her face in the house: lamp (the chair by the fire), fire (the same, lamps out),
## moon (the garden's fire pit). expose=E as the portrait's light meter would. head=YAW:PITCH turns it and eyes=YAW:PITCH the eyes in it, in degrees.
## blink=0..1 shuts her eyes that far. plain: her as Performance and Mobile show her.

var _shots: Array[Dictionary] = []
var _out: String = "user://person"
var _with: String = "studio"
var _expose: float = 1.0
var _head: Vector2 = Vector2.ZERO
var _eyes: Vector2 = Vector2.ZERO
var _plain: bool = false
var _blink: float = 0.05

## As measured beside her in the house: where each stands from her eyes (x to her left, z ahead), its colour, strength, reach and falling off.
const HOUSE: Dictionary = {
	"fire": [[Vector3(-1.61, -0.51, 1.04), Color(1.0, 0.6, 0.28), 1.79, 7.5, 1.1], [Vector3(-1.44, -0.93, 1.17), Color(1.0, 0.5, 0.2), 0.35, 3.0, 1.0]],
	"lamp": [[Vector3(-1.61, -0.51, 1.04), Color(1.0, 0.6, 0.28), 1.79, 7.5, 1.1], [Vector3(-1.44, -0.93, 1.17), Color(1.0, 0.5, 0.2), 0.35, 3.0, 1.0],
		[Vector3(0.1, 0.97, 1.22), Color(1.0, 0.8, 0.56), 1.9, 6.0, 1.0], [Vector3(-0.41, -0.01, -1.59), Color(1.0, 0.8, 0.56), 0.75, 2.3, 1.0],
		[Vector3(-0.17, 0.92, 4.07), Color(1.0, 0.8, 0.56), 2.0, 5.2, 1.0], [Vector3(0.61, -0.06, 3.59), Color(1.0, 0.8, 0.56), 1.5, 4.5, 1.0]],
	"moon": [[Vector3(-0.04, -0.37, 2.13), Color(1.0, 0.6, 0.28), 2.63, 8.5, 1.1], [Vector3(-0.05, -0.52, 2.13), Color(1.0, 0.5, 0.2), 0.49, 3.0, 1.0],
		[Vector3(0.35, 1.33, 0.23), Color(1.0, 0.74, 0.46), 0.55, 5.5, 1.0]],
}

func _ready() -> void:
	Settings.persist = false
	Settings.set_preset(Settings.Preset.HIGH)
	Settings.graphics["sdfgi"] = false
	# The game has 2x; the software renderer can do only 4x, or none.
	get_viewport().msaa_3d = Viewport.MSAA_4X
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			_out = a.trim_prefix("out=")
		elif a.begins_with("light="):
			_with = a.trim_prefix("light=")
		elif a.begins_with("expose="):
			_expose = float(a.trim_prefix("expose="))
		elif a.begins_with("head="):
			_head = Vector2(float(a.get_slice("=", 1).get_slice(":", 0)), float(a.get_slice(":", 1)))
		elif a.begins_with("cam="):
			var p: PackedStringArray = a.trim_prefix("cam=").split(":")
			_shots.append({"name": p[0], "from": _vec(p[1]), "to": _vec(p[2]), "fov": float(p[3])})
		elif a.begins_with("blink="):
			_blink = float(a.trim_prefix("blink="))
		elif a == "plain":
			_plain = true
		elif a.begins_with("eyes="):
			_eyes = Vector2(float(a.get_slice("=", 1).get_slice(":", 0)), float(a.get_slice(":", 1)))
	_light()
	var model: Node3D = (load("res://models/person/person.glb" if _plain else "res://models/person/person_fine.glb") as PackedScene).instantiate()
	add_child(model)
	for m: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m as MeshInstance3D
		mi.lod_bias = 6.0 if String(mi.name) in ["Hair", "Lash", "Strands"] else 1.0 # as person.gd has it
		for k: Array in [[&"squint", 0.18], [&"blink_l", _blink], [&"blink_r", _blink], [&"smile", 0.16], [&"press", 0.1]]:
			var i: int = mi.find_blend_shape_by_name(k[0])
			if i >= 0:
				mi.set_blend_shape_value(i, k[1])
		if HOUSE.has(_with):
			mi.set_instance_shader_parameter(&"fire_at", Vector3(0.0, 1.55, 0.085) + (HOUSE[_with][0][0] as Vector3))
			mi.set_instance_shader_parameter(&"fire_glow", 1.0)
	var bones: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var turned: Quaternion = Quaternion(Vector3.UP, deg_to_rad(_head.x)) * Quaternion(Vector3.RIGHT, deg_to_rad(_head.y))
	bones.set_bone_pose_rotation(bones.find_bone("head"), turned)
	for e: String in ["eye_l", "eye_r"]:
		bones.set_bone_pose_rotation(bones.find_bone(e), Quaternion(Vector3.UP, deg_to_rad(_eyes.x)) * Quaternion(Vector3.RIGHT, deg_to_rad(_eyes.y)))
	_run.call_deferred()

func _vec(s: String) -> Vector3:
	var p: PackedStringArray = s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _light() -> void:
	var env: Environment = Environment.new()
	var sky: Sky = Sky.new()
	var pan: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	pan.sky_top_color = Color(0.32, 0.36, 0.46)
	pan.sky_horizon_color = Color(0.62, 0.52, 0.42)
	pan.ground_horizon_color = Color(0.42, 0.32, 0.24)
	pan.ground_bottom_color = Color(0.16, 0.11, 0.08)
	sky.sky_material = pan
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.15, 0.14)
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	if _with != "studio":
		# The house's own picture settings, and about what its night sky gives.
		env.background_color = Color(0.030, 0.026, 0.024) if _with != "moon" else Color(0.010, 0.014, 0.026)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.10, 0.13, 0.22)
		env.ambient_light_energy = 0.55
		env.tonemap_exposure = 1.4
		env.tonemap_white = 6.0
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.06
		env.adjustment_saturation = 1.12
		env.glow_enabled = true
		env.glow_intensity = 0.55
		env.glow_strength = 0.95
		env.glow_bloom = 0.02
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		env.glow_hdr_threshold = 1.1
		env.glow_hdr_scale = 1.4
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	for l: Array in HOUSE.get(_with, []):
		var o: OmniLight3D = OmniLight3D.new()
		o.position = Vector3(0.0, 1.612, 0.085) + (l[0] as Vector3)
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = l[3]
		o.omni_attenuation = l[4]
		o.light_specular = 0.4
		o.light_size = 0.0
		o.shadow_enabled = float(l[2]) > 1.6
		add_child(o)
	if _with == "moon":
		var moon: DirectionalLight3D = DirectionalLight3D.new()
		moon.light_color = Color(0.62, 0.74, 1.0)
		moon.light_energy = 0.32
		moon.shadow_enabled = true
		add_child(moon)
		moon.look_at_from_position(Vector3(0.816, 0.343, 0.466), Vector3.ZERO)
	for l: Array in [] if _with != "studio" else [[Vector3(1.9, 2.5, 2.2), Color(1.0, 0.84, 0.68), 5.0], [Vector3(-2.3, 1.9, 0.8), Color(0.72, 0.82, 1.0), 1.6], [Vector3(-0.6, 2.4, -2.4), Color(1.0, 0.9, 0.78), 4.0]]:
		var o: OmniLight3D = OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2]
		o.light_size = 0.08
		o.omni_range = 8.0
		o.shadow_enabled = true
		add_child(o)
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(12.0, 12.0)
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(0.35, 0.29, 0.23)
	plane.material = m
	floor_mesh.mesh = plane
	add_child(floor_mesh)

func _run() -> void:
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	cam.near = 0.03
	if _expose != 1.0:
		cam.attributes = CameraAttributesPractical.new()
		cam.attributes.exposure_multiplier = _expose
	DirAccess.make_dir_recursive_absolute(_out)
	for s: Dictionary in _shots:
		cam.global_position = s["from"]
		cam.look_at(s["to"])
		cam.fov = s["fov"]
		for i: int in 6:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, s["name"]])
	get_tree().quit()
