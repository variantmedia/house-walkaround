class_name Terrain
extends Node3D
## Reports what the ground is made of, from the same mask that shades it.

const RECT: Rect2 = Rect2(-45.0, -35.0, 90.0, 90.0)
@export var mask: Texture2D
var _image: Image

func _ready() -> void:
	if mask != null:
		_image = mask.get_image()
		if _image != null and _image.is_compressed():
			_image.decompress()

func surface_at(point: Vector3) -> StringName:
	if _image == null:
		return &"grass"
	var uv: Vector2 = (Vector2(point.x, point.z) - RECT.position) / RECT.size
	if uv.x < 0.0 or uv.y < 0.0 or uv.x >= 1.0 or uv.y >= 1.0:
		return &"leaves"
	var c: Color = _image.get_pixelv(Vector2i(uv * Vector2(_image.get_size())))
	if c.r > 0.5:
		return &"stone"
	return &"leaves" if c.g > 0.5 else &"grass"
