class_name FurnitureShadows
extends Resource
## The furniture of each house joined into a few unseen shapes that cast its shadows. Every time a lamp draws its
## shadows again, which it does whenever anybody moves near it, it would otherwise draw some three hundred things.
## The walls have long had a shell of their own for this. Built by tools/bake_shadows.gd.

const PATH: String = "res://models/house_shadows.res"

## House name -> the shapes, each for a few metres of one storey.
@export var shapes: Dictionary[String, Array] = {}
## House name -> path of each thing that is in them -> the box it filled, so that a test can tell if it has moved.
@export var things: Dictionary[String, Dictionary] = {}

## Off while they are being built, so that the furniture is seen casting for itself.
static var in_use: bool = true

static func give(house: Node3D) -> void:
	if not in_use or not ResourceLoader.exists(PATH):
		return
	var all: FurnitureShadows = load(PATH) as FurnitureShadows
	for path: NodePath in all.things.get(String(house.name), {}):
		var m: MeshInstance3D = house.get_node_or_null(path) as MeshInstance3D
		if m != null:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for shape: ArrayMesh in all.shapes.get(String(house.name), []):
		var m: MeshInstance3D = MeshInstance3D.new()
		m.name = "FurnitureShadow"
		m.mesh = shape
		m.layers = 4
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		house.add_child(m, true)
