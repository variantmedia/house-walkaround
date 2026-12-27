class_name FootShade
extends Node3D
## A soft dark patch on the ground under each foot, for the Simple version of her. The presets that use it have no lamp
## shadows, and without any she would seem to float.

const HIGH: float = 0.30   # a foot lifted this far leaves no patch
const DARK: float = 0.62

var _patches: Array[Decal] = []

func _init() -> void:
	name = "FootShade"
	top_level = true
	var fade: Gradient = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	fade.colors = PackedColorArray([Color(0, 0, 0, 1), Color(0, 0, 0, 0.62), Color(0, 0, 0, 0)])
	var round_: GradientTexture2D = GradientTexture2D.new()
	round_.gradient = fade
	round_.fill = GradientTexture2D.FILL_RADIAL
	round_.fill_from = Vector2(0.5, 0.5)
	round_.fill_to = Vector2(1.0, 0.5)
	for k: int in 2:
		var d: Decal = Decal.new()
		d.texture_albedo = round_
		# Only what is below her soles, and only a little way: a stair's next tread gets none.
		d.size = Vector3(0.30, 0.16, 0.50)
		d.upper_fade = 0.02
		d.lower_fade = 0.3
		d.normal_fade = 0.4
		d.hide()
		add_child(d)
		_patches.append(d)

## ground(at) is Person.ground_at. facing: which way she faces.
func follow(k: int, sole: Vector3, facing: float, ground: Callable, seen: bool) -> void:
	var d: Decal = _patches[k]
	var hit: Dictionary = ground.call(sole) if seen else {}
	d.visible = not hit.is_empty() and sole.y - float(hit["y"]) < HIGH
	if not d.visible:
		return
	var up: float = clampf((sole.y - float(hit["y"])) / HIGH, 0.0, 1.0)
	d.global_transform = Transform3D(Basis(Vector3.UP, facing), Vector3(sole.x, float(hit["y"]) - 0.05, sole.z))
	d.modulate = Color(1, 1, 1, DARK * (1.0 - up) * (1.0 - up))
