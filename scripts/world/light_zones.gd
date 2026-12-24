class_name LightZones
extends Node
## The Mobile renderer lights each mesh with at most eight lamps, and it counts lamps on
## the far side of a wall or floor. There, each lamp is limited to the room or storey it
## hangs in, so the eight that count are the ones you can see. Forward+ needs none of this.

const FIRST_BIT: int = 8

## One box for each room or storey. Everything outside them shares the last zone.
@export var zones: Array[AABB] = []
@export var on_every_renderer: bool = false

func _ready() -> void:
	if on_every_renderer or RenderingServer.get_current_rendering_method() == "mobile":
		apply.call_deferred(get_parent())

func apply(root: Node) -> void:
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var item: GeometryInstance3D = node as GeometryInstance3D
		item.layers |= bits_of(item.global_transform * item.get_aabb())
	for node: Node in root.find_children("*", "Light3D", true, false):
		if node is DirectionalLight3D:
			continue
		var light: Light3D = node as Light3D
		light.light_cull_mask = zone_bit(light.global_position)

func zone_bit(at: Vector3) -> int:
	for i: int in zones.size():
		if zones[i].has_point(at):
			return 1 << (FIRST_BIT + i)
	return 1 << (FIRST_BIT + zones.size())

## Every zone a box reaches into by more than a hand's width.
func bits_of(box: AABB) -> int:
	var bits: int = 0
	var inside: bool = false
	for i: int in zones.size():
		if zones[i].grow(-0.12).intersects(box):
			bits |= 1 << (FIRST_BIT + i)
		inside = inside or zones[i].grow(0.05).encloses(box)
	if not inside:
		bits |= 1 << (FIRST_BIT + zones.size())
	return bits
