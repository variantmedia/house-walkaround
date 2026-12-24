class_name LightZones
extends Node
## The Mobile renderer lights each mesh with at most eight lamps, and it counts lamps on
## the far side of a wall or floor. There, each lamp is limited to the room or storey it
## hangs in, so the eight that count are the ones you can see. Forward+ needs none of this.

const FIRST_BIT: int = 8
const MOST: int = 8
const REACH: Vector3 = Vector3(0.12, 0.02, 0.12)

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
	_thin_out(root)
	# There, a room's own soft light fades to night sky at the edges of its probe, which left the floors blue.
	for node: Node in root.find_children("*", "ReflectionProbe", true, false):
		var probe: ReflectionProbe = node as ReflectionProbe
		probe.blend_distance = 0.01
		probe.size.y += 0.12

## Keeps the strongest lamps of each room and drops the faint accents. With more than a mesh can use,
## neighbouring floor pieces would pick different ones and show a hard edge where they meet.
func _thin_out(root: Node) -> void:
	for i: int in zones.size():
		var here: Array[OmniLight3D] = []
		for node: Node in root.find_children("*", "OmniLight3D", true, false):
			var lamp: OmniLight3D = node as OmniLight3D
			if lamp.light_cull_mask == 1 << (FIRST_BIT + i):
				here.append(lamp)
		here.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool: return a.light_energy * a.omni_range > b.light_energy * b.omni_range)
		for lamp: OmniLight3D in here.slice(MOST):
			lamp.light_cull_mask = 0

func zone_bit(at: Vector3) -> int:
	for i: int in zones.size():
		if zones[i].has_point(at):
			return 1 << (FIRST_BIT + i)
	return 1 << (FIRST_BIT + zones.size())

## Every zone a box reaches into by more than a hand's width, or for floors and rugs a finger's.
func bits_of(box: AABB) -> int:
	var bits: int = 0
	var inside: bool = false
	for i: int in zones.size():
		var inner: AABB = AABB(zones[i].position + REACH, zones[i].size - REACH * 2.0)
		if inner.intersects(box):
			bits |= 1 << (FIRST_BIT + i)
		# A floor may run a little past its room: its lamps still come from inside.
		inside = inside or zones[i].grow(0.6 if box.size.y < 0.5 and bits != 0 else 0.05).encloses(box)
	if not inside:
		bits |= 1 << (FIRST_BIT + zones.size())
	return bits
