class_name WaterVolume
extends Node3D
## A body of water described by a flat outline, a surface height and a depth.
## Works for any shape without needing convex trigger pieces.

@export var outline: PackedVector2Array = PackedVector2Array()
@export var depth: float = 3.0
## Hot tub water is for sitting; pool water allows swimming.
@export var tint: Color = Color(0.05, 0.42, 0.45)

var surface_y: float:
	get:
		return global_position.y

func _ready() -> void:
	add_to_group(&"water")

func contains(point: Vector3, headroom: float = 0.0) -> bool:
	if point.y > surface_y or point.y < surface_y - depth - headroom:
		return false
	var local: Vector3 = to_local(point)
	return Geometry2D.is_point_in_polygon(Vector2(local.x, local.z), outline)

## The middle of it on the surface, and how far it goes from there to its nearest side.
func middle() -> Vector3:
	var sum: Vector2 = Vector2.ZERO
	for p: Vector2 in outline:
		sum += p / outline.size()
	return to_global(Vector3(sum.x, 0.0, sum.y))

func reach() -> float:
	var at: Vector3 = to_local(middle())
	var least: float = INF
	for p: Vector2 in outline:
		least = minf(least, p.distance_to(Vector2(at.x, at.z)))
	return least

## Finds water at a point. headroom widens the test below the bottom, because a
## swimmer's feet origin can sit under the floor in shallow water.
static func find_at(tree: SceneTree, point: Vector3, headroom: float) -> WaterVolume:
	for node: Node in tree.get_nodes_in_group(&"water"):
		var w: WaterVolume = node as WaterVolume
		if w.contains(point, headroom):
			return w
	return null
