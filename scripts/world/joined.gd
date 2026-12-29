class_name Joined
extends Resource
## What never moves, joined into a few large pieces by what it is made of. Drawn one by one, the walls, furniture and
## garden came to some seven hundred pieces in some sixty materials, and the moon drew many of them again, twice.
## The scenes stay as they are. scripts/world/joined_up.gd draws these instead, and tools/bake_joined.gd makes them.

const PATH: String = "res://models/joined.res"

## Always drawn in place of what they are made from: {"mesh", "layers"}.
@export var always: Array[Dictionary] = []
## Drawn in place of the furniture of one storey from a little way off, a little plainer:
## {"mesh", "house", "box", "things": path from the world -> the box it filled}.
@export var distant: Array[Dictionary] = []
## Unseen, and cast the shadows of what they are made from: {"mesh", "layers"}.
@export var shadows: Array[Dictionary] = []
## What the first and the last are made from, in the same way. By the boxes a test can tell if something has moved.
@export var drawn: Dictionary[NodePath, AABB] = {}
@export var cast: Dictionary[NodePath, AABB] = {}
