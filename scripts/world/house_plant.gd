class_name HousePlant
extends Node3D
## A plant in a pot. The numbers say how it is built, so the greenery simulation
## can move it: a palm nods slowly, a snake plant hardly at all, and a hanging
## basket swings from its hook.

## Where it bends from, above this node's origin; 0 for a hanging plant, whose hook is the origin.
@export var root_height: float = 0.2
## From there to its furthest leaf.
@export var height: float = 0.6
## How fast it sways when let go, in swings a second.
@export var hz: float = 1.2
## 0 swings for ever, 1 settles without a swing.
@export var damping: float = 0.14
@export var hanging: bool = false
## How much of the garden's wind gets here: none in a closed room.
@export var exposure: float = 0.0
@export var spread: float = 0.4

func _ready() -> void:
	add_to_group(&"house_plants")

func root_point() -> Vector3:
	return global_transform * Vector3(0.0, root_height, 0.0)

func reach() -> float:
	return height * global_transform.basis.y.length()

## A hand from where the player stands.
func touch(_from: Vector3) -> void:
	pass
