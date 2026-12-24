class_name LightZones
extends Node
## The Mobile renderer lights each mesh with at most eight lamps, and it counts lamps on
## the far side of a wall or floor. There, each lamp is limited to the room or storey it
## hangs in, so the eight that count are the ones you can see. Forward+ needs none of this.

const FIRST_BIT: int = 8
const MOST: int = 8
## Lamps weaker than this (energy times reach) are accents that can be spared.
const MINOR: float = 4.0

## One box for each room or storey. Everything outside them shares the last zone.
@export var zones: Array[AABB] = []
@export var on_every_renderer: bool = false

var _crowded: Dictionary = {}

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

## Where more lamps reach a mesh than it can use, the renderer drops some of them blindly. This turns
## off the lamps indoors that are never among the strongest on anything, starting with the weakest.
func _thin_out(root: Node) -> void:
	var lamps: Array[OmniLight3D] = []
	for node: Node in root.find_children("*", "OmniLight3D", true, false):
		var lamp: OmniLight3D = node as OmniLight3D
		if lamp.light_cull_mask != 1 << (FIRST_BIT + zones.size()):
			lamps.append(lamp)
	lamps.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool: return a.light_energy * a.omni_range < b.light_energy * b.omni_range)
	var spare: Dictionary = {}
	for lamp: OmniLight3D in lamps:
		spare[lamp] = lamp.light_energy * lamp.omni_range < MINOR
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		var here: Array[OmniLight3D] = []
		for lamp: OmniLight3D in lamps:
			if lamp.light_cull_mask & mesh.layers and _strength(lamp, box) > 0.0:
				here.append(lamp)
		if here.size() <= MOST:
			continue
		here.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool: return _strength(a, box) > _strength(b, box))
		for i: int in MOST:
			spare[here[i]] = false
		for i: int in range(MOST, here.size()):
			_crowded[here[i]] = true
	for lamp: OmniLight3D in lamps:
		if spare[lamp] and _crowded.has(lamp):
			lamp.light_cull_mask = 0

static func _strength(lamp: OmniLight3D, box: AABB) -> float:
	var away: float = lamp.global_position.distance_to(lamp.global_position.clamp(box.position, box.end)) / lamp.omni_range
	return lamp.light_energy * pow(maxf(1.0 - away * away, 0.0), 2.0)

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
