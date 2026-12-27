class_name FootShade
extends Node3D
## A soft dark patch on the ground under each foot, for the Simple version of her. The presets that use it have no lamp
## shadows, and without any she would seem to float. It is a flat patch and not a decal: on the Mobile renderer a decal
## that touches her takes the lamplight off her clothes.

const HIGH: float = 0.30   # a foot lifted this far leaves no patch
const DARK: float = 0.72
const SIZE: Vector2 = Vector2(0.30, 0.46)

var patches: Array[MeshInstance3D] = []

func _init() -> void:
	name = "FootShade"
	top_level = true
	var flat: PlaneMesh = PlaneMesh.new()
	flat.size = SIZE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://shaders/person/foot_shade.gdshader") as Shader
	flat.material = mat
	for k: int in 2:
		var p: MeshInstance3D = MeshInstance3D.new()
		p.mesh = flat
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		p.hide()
		add_child(p)
		patches.append(p)

## ground(at) is Person.ground_at. facing: which way she faces.
func follow(k: int, sole: Vector3, facing: float, ground: Callable, seen: bool) -> void:
	var p: MeshInstance3D = patches[k]
	var hit: Dictionary = ground.call(sole) if seen else {}
	p.visible = not hit.is_empty() and sole.y - float(hit["y"]) < HIGH
	if not p.visible:
		return
	var up: Vector3 = hit["normal"]
	var side: Vector3 = (Basis(Vector3.UP, facing) * Vector3.RIGHT).slide(up).normalized()
	p.global_transform = Transform3D(Basis(side, up, side.cross(up)), Vector3(sole.x, float(hit["y"]) + 0.004, sole.z))
	var near: float = 1.0 - clampf((sole.y - float(hit["y"])) / HIGH, 0.0, 1.0)
	p.set_instance_shader_parameter(&"dark", DARK * near * near)
