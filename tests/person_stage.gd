extends Node3D
## A small bare room for looking at the person closely, without loading the house.
## godot --path . res://tests/person_stage.tscn -- out=/tmp/p cam=NAME:x,y,z:x,y,z:FOV ...

var _shots: Array[Dictionary] = []
var _out: String = "user://person"

func _ready() -> void:
	# As the High preset has it.
	get_viewport().msaa_3d = Viewport.MSAA_2X
	Settings.persist = false
	Settings.set_preset(Settings.Preset.HIGH)
	Settings.graphics["sdfgi"] = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			_out = a.trim_prefix("out=")
		elif a.begins_with("cam="):
			var p: PackedStringArray = a.trim_prefix("cam=").split(":")
			_shots.append({"name": p[0], "from": _vec(p[1]), "to": _vec(p[2]), "fov": float(p[3])})
	_light()
	var model: Node3D = (load("res://models/person/person.glb") as PackedScene).instantiate()
	add_child(model)
	for m: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m as MeshInstance3D
		for k: Array in [[&"squint", 0.18], [&"blink_l", 0.05], [&"blink_r", 0.05], [&"smile", 0.16], [&"press", 0.1]]:
			var i: int = mi.find_blend_shape_by_name(k[0])
			if i >= 0:
				mi.set_blend_shape_value(i, k[1])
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
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	for l: Array in [[Vector3(1.9, 2.5, 2.2), Color(1.0, 0.84, 0.68), 5.0], [Vector3(-2.3, 1.9, 0.8), Color(0.72, 0.82, 1.0), 1.6], [Vector3(-0.6, 2.4, -2.4), Color(1.0, 0.9, 0.78), 4.0]]:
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
	DirAccess.make_dir_recursive_absolute(_out)
	for s: Dictionary in _shots:
		cam.global_position = s["from"]
		cam.look_at(s["to"])
		cam.fov = s["fov"]
		for i: int in 6:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, s["name"]])
	get_tree().quit()
