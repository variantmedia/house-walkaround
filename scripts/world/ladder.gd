class_name Ladder
extends Node3D
## A ladder she climbs by herself, up or down, once you have asked her to. Its origin is on the ground under the rungs, and
## it is climbed facing -Z, onto a floor level with the last rung. Built by tools/pipeline/ladder.py.

@export var rungs: int = 20
@export var step: float = 0.30
## Going down is offered from the floor at the top, or by walking out through it.
@export var edge: float = 0.03

func _ready() -> void:
	# Whoever walks out through the gap at the top finds herself on the ladder, not under it.
	var way_out: Area3D = Area3D.new()
	way_out.collision_layer = 0
	way_out.collision_mask = 4
	var place: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.70, 1.2, 0.06)
	place.shape = box
	way_out.add_child(place)
	way_out.position = Vector3(0.0, height() + 0.9, edge)
	way_out.body_entered.connect(_on_way_out)
	add_child(way_out)

func height() -> float:
	return rungs * step

func shape() -> PersonLadder.Shape:
	return PersonLadder.Shape.new(rungs, step)

## Facing the wall: x to her left, y up, z the way she faces.
func climbing_frame() -> Transform3D:
	var way: Vector3 = -global_basis.z.normalized()
	return Transform3D(Basis(Vector3.UP.cross(way), Vector3.UP, way), global_position)

## Whether someone at this height would be going down.
func from_top(at: Vector3) -> bool:
	return to_local(at).y > height() * 0.5

## Somebody who runs or jumps off means to.
func _on_way_out(body: Node3D) -> void:
	var player: Player = body as Player
	if player != null and player.state_name() == &"Walking" and player.free_to_use() and from_top(player.global_position):
		player.climb_ladder.call_deferred(self)
