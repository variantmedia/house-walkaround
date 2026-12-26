class_name TreeShake
extends Area3D
## Lets the player give an old tree a push, which sets its twigs shivering and brings down some leaves.

func prompt() -> String:
	return "Shake the tree"

func touch_kind() -> StringName:
	return &"push"

func touch_time() -> float:
	return 0.9

## The bark facing her, at chest height.
func touch_point(from: Vector3) -> Vector3:
	var at: Vector3 = Vector3(global_position.x, from.y + 1.25, global_position.z)
	var toward: Vector3 = Vector3(from.x - at.x, 0.0, from.z - at.z).normalized()
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + toward * 1.6, at, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else at + toward * 0.2

func interact(player: Player) -> void:
	var greenery: Greenery = Greenery.current
	if greenery == null:
		return
	var tree: int = greenery.nearest_tree(global_position)
	if tree == 0:
		return
	var way: Vector2 = Vector2(global_position.x - player.global_position.x, global_position.z - player.global_position.z).normalized()
	greenery.knock(tree, way, 0.045)
	greenery.brushed.emit(tree, greenery.kind_of(tree), 2.0)
