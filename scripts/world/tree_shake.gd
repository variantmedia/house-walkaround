class_name TreeShake
extends Area3D
## Lets the player give an old tree a push, which sets its twigs shivering and brings down some leaves.

func prompt() -> String:
	return "Shake the tree"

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
