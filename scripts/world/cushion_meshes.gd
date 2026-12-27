class_name CushionMeshes
extends Resource
## The soft parts of the furniture round each seat, cut fine enough to take a dent, by tools/bake_cushions.gd.
## They are drawn only while something presses on them or has just stopped; the rest of the time the furniture's own mesh is.

## name -> ArrayMesh, with only the soft surfaces.
@export var meshes: Dictionary = {}
## SeatShapes.key of a seat -> [{"node": path from the world, "mesh": name, "surfaces": which of the node's own it replaces}]
@export var places: Dictionary = {}

static func soft(m: Material) -> bool:
	return m is BaseMaterial3D and SOFT.has(m.resource_path.get_file().get_basename())

## What gives, by the name of its material.
const SOFT: PackedStringArray = ["canvas", "linen", "quilt", "wool", "ph_sofa_02", "ph_sofa_03", "ph_sofa_03_fringe", "ph_Armchair_01", "ph_throw_pillows_01"]
