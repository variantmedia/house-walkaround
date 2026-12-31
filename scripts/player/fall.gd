class_name Fall
extends RefCounted
## Where a fall is going to end, if nothing changes.

## A fall that ends as fast as this is more than her knees can take in a stride: over two metres.
const HARD: float = 7.0
## Water no deeper than this she can stand in.
const SHALLOW: float = 1.95
## A drop towards a tub is drawn over its middle from this far outside it.
const REACH: float = 0.60
const MIDDLE: float = 0.50

var time: float = 0.0
var at: Vector3 = Vector3.ZERO
var speed: float = 0.0
## What she comes down in, or null for dry ground.
var water: WaterVolume

## Follows her down, a thirtieth of a second at a time. Null if there is nothing under her for a long way.
static func ahead(player: Player) -> Fall:
	var f: Fall = Fall.new()
	f.at = player.global_position
	var v: Vector3 = player.velocity
	for i: int in 90:
		var next: Vector3 = f.at + v / 30.0
		v.y = maxf(v.y - player.gravity / 30.0, -30.0)
		f.time += 1.0 / 30.0
		f.speed = -v.y
		var w: WaterVolume = WaterVolume.find_at(player.get_tree(), next, 0.0)
		if w != null:
			f.at = next
			f.water = w
			return f
		var hit: Dictionary = player.first_solid(f.at + Vector3.UP * 0.3, next)
		if not hit.is_empty() and v.y < 0.0 and (hit["normal"] as Vector3).y > 0.5:
			f.at = hit["position"]
			return f
		f.at = next
	return null

func is_hard() -> bool:
	return speed > HARD

## The way to move over, on the flat, to come down well inside a tub that she would otherwise only just hit or miss. INF
## if there is none to come down in.
func off_the_tub(player: Player) -> Vector3:
	if not is_hard():
		return Vector3.INF
	for node: Node in player.get_tree().get_nodes_in_group(&"water"):
		var w: WaterVolume = node as WaterVolume
		if w.depth > SHALLOW or at.y < w.surface_y - 0.8 or at.y > w.surface_y + 0.4:
			continue
		var middle: Vector3 = w.middle()
		var off: Vector3 = (middle - at) * Vector3(1.0, 0.0, 1.0)
		if off.length() < w.reach() + REACH:
			return off - off.limit_length(MIDDLE)
	return Vector3.INF
