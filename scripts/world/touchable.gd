class_name Touchable
extends Resource
## The house as she feels it: the surfaces you see, not the plain boxes she bumps into. Cut into blocks, so that the ones
## round her can be made ready first. scripts/world/touch_world.gd makes them solid, and tools/bake_touch.gd makes the file.

const PATH: String = "res://models/touch.res"

## What stands still, in the world: {"box", "faces": three points for each triangle, "soft"}.
@export var blocks: Array[Dictionary] = []
## What moves, each in its own space: {"path": from the world, "faces", "soft"}.
@export var moving: Array[Dictionary] = []
## What the blocks are made from: path from the world -> the box it fills. By these a test can tell if something has moved.
@export var made_from: Dictionary[NodePath, AABB] = {}
