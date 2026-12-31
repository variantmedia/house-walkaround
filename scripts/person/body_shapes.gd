class_name BodyShapes
extends Resource
## The shape of her own body in what she wears, bone by bone, for her hands and arms to feel (person_self.gd).
## Cut from her clothes and skin by tools/bake_body.gd.

const PATH: String = "res://models/person/body.res"

## For the plain version of her and the finer one, the pieces of her: {bone, points}. The points are the corners of a
## convex shape, from the joint of that bone, as she stands in the model.
@export var plain: Array[Dictionary] = []
@export var fine: Array[Dictionary] = []
