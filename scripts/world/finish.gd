class_name Finish
extends RefCounted
## Swaps the plain paint, plaster and wood of the house for ones that look lived with (shaders/lived.gdshader), and back.
## It changes the meshes' own materials, so nothing is drawn twice and nothing is batched differently.

const SHADER: String = "res://shaders/lived.gdshader"
const NOISE: String = "res://textures/patterns/noise.png"
## What each is like, beyond what its own file says.
const KINDS: Dictionary = {
	"paint": {"patches": 0.055, "shine": 0.17, "brush": 0.055, "uneven": 0.22, "rubbed": 0.75, "scuffs": 0.7},
	"plaster": {"patches": 0.13, "shine": 0.12, "uneven": 1.0, "rubbed": 0.0, "scuffs": 0.45},
	"timber": {"patches": 0.13, "shine": 0.12, "rubbed": 0.2, "scuffs": 0.3, "under": Color(0.60, 0.44, 0.29)},
	"door_wood": {"patches": 0.10, "shine": 0.16, "rubbed": 0.55, "scuffs": 0.7, "under": Color(0.66, 0.48, 0.31)},
	"oak": {"patches": 0.10, "shine": 0.18, "rubbed": 0.5, "scuffs": 0.6, "under": Color(0.76, 0.60, 0.41)},
}

var _lived: Dictionary[Material, ShaderMaterial] = {}
var _where: Array[Array] = []
var _on: bool = false
var _clean: float = -1.0

func put_on(root: Node, on: bool) -> void:
	if on == _on:
		return
	_on = on
	# Window panes that have been leaned on and wiped: what they reflect is a little blurred in patches.
	var panes: BaseMaterial3D = load("res://materials/glass.tres") as BaseMaterial3D
	if _clean < 0.0:
		_clean = panes.roughness
	panes.roughness = 0.30 if on else _clean
	panes.roughness_texture = load(NOISE) as Texture2D if on else null
	if _where.is_empty():
		_find(root)
	for w: Array in _where:
		if w[0] is Mesh:
			(w[0] as Mesh).surface_set_material(w[1], _lived[w[2]] if on else w[2])
		elif is_instance_valid(w[0]):
			(w[0] as MeshInstance3D).set_surface_override_material(w[1], _lived[w[2]] if on else w[2])

## What a plain material looks like now.
func worn(plain: Material) -> Material:
	return _lived.get(plain, plain) if _on else plain

func _find(root: Node) -> void:
	for kind: String in KINDS:
		var plain: BaseMaterial3D = load("res://materials/%s.tres" % kind) as BaseMaterial3D
		_lived[plain] = _make(plain, KINDS[kind])
	var seen: Dictionary[Mesh, bool] = {}
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		if n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
			for i: int in (n as MeshInstance3D).get_surface_override_material_count():
				var over: Material = (n as MeshInstance3D).get_surface_override_material(i)
				if over != null and _lived.has(over):
					_where.append([n, i, over])
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			mesh = (n as MultiMeshInstance3D).multimesh.mesh
		if mesh == null or seen.has(mesh):
			continue
		seen[mesh] = true
		for i: int in mesh.get_surface_count():
			var own: Material = mesh.surface_get_material(i)
			if own != null and _lived.has(own):
				_where.append([mesh, i, own])

func _make(plain: BaseMaterial3D, more: Dictionary) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(SHADER) as Shader
	m.set_shader_parameter(&"noise_tex", load(NOISE))
	m.set_shader_parameter(&"tint", plain.albedo_color)
	m.set_shader_parameter(&"uv_scale", Vector2(plain.uv1_scale.x, plain.uv1_scale.y))
	if plain is ORMMaterial3D:
		m.set_shader_parameter(&"diff_tex", plain.albedo_texture)
		m.set_shader_parameter(&"nor_tex", plain.normal_texture)
		m.set_shader_parameter(&"arm_tex", plain.orm_texture)
		m.set_shader_parameter(&"depth", plain.normal_scale)
	else:
		m.set_shader_parameter(&"rough", plain.roughness)
		m.set_shader_parameter(&"metal", plain.metallic)
		m.set_shader_parameter(&"depth", 0.0)
	for key: String in more:
		m.set_shader_parameter(key, more[key])
	return m
