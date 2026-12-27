extends Node3D
## Keeps furniture cheap: indoor props sit on their own render layer, so the moon
## never draws them into its shadow maps, and small items fade out with distance.
## Books come in two versions, a detailed one up close and a plain one further off.

const INDOOR_LAYER: int = 4
const BOOK_REACH: float = 5.5
## Nodes with these names sit on or inside something that casts for them, or are only light and air.
const NO_SHADOW: PackedStringArray = ["Books", "Fine", "Motes", "Lights"]

@export var skip: PackedStringArray = ["Structure", "Climbers", "ShadowShell", "Hearth"]

var _limits: Dictionary = {}

func _ready() -> void:
	for child: Node in get_children():
		if skip.has(String(child.name)):
			continue
		var lamp: bool = String(child.name).contains("Lamp") or String(child.name).contains("Lantern")
		var hanging: bool = String(child.name).begins_with("LanternChandelier")
		for node: Node in child.find_children("*", "MeshInstance3D", true, false):
			var mesh: MeshInstance3D = node as MeshInstance3D
			mesh.layers = INDOOR_LAYER
			if hanging:
				# The bulb is inside the frame, which would throw blotches on the ceiling.
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var box: Vector3 = mesh.get_aabb().size
			if minf(box.x, minf(box.y, box.z)) < 0.03:
				# Rugs and prints lie flat against a surface: their shadow is never seen.
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for kind: String in NO_SHADOW:
				if String(mesh.name).begins_with(kind):
					mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var size: float = (mesh.global_transform.basis * mesh.get_aabb().size).abs().length()
			_limits[mesh] = 60.0 if lamp else 12.0 if String(mesh.name).begins_with("Fine") or String(mesh.name).begins_with("Motes") else 15.0 if size < 0.6 else 30.0 if size < 1.0 else 90.0
	FurnitureShadows.give(self)
	Settings.changed.connect(_apply)
	_apply()

func _apply() -> void:
	var reach: float = Settings.graphics["view_distance"]
	for mesh: MeshInstance3D in _limits:
		mesh.visibility_range_end = float(_limits[mesh]) * reach
		var near: float = mesh.get_aabb().size.length() * 0.5 + BOOK_REACH * reach
		if String(mesh.name).begins_with("BooksNear"):
			mesh.visibility_range_end = near
			mesh.visibility_range_end_margin = 0.25
		elif String(mesh.name).begins_with("BooksFar"):
			# Starts a little early, so there is never a moment with no books at all.
			mesh.visibility_range_begin = maxf(near - 0.4, 0.0)
			mesh.visibility_range_begin_margin = 0.25
