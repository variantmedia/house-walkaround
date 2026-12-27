extends Node
## Measures every seat in the world from the meshes around it, so that she can fit each one.
## Writes models/person/seats.res. Run after the world or its furniture changes:
##   godot --headless --path . res://tools/bake_seats.tscn

const STEPS: int = 34
## What gives under her, by the name of its model or of what covers it.
const SOFT: Array[String] = ["sofa", "armchair", "beanbag", "linen", "quilt", "cushion"]

var probe: MeshProbe

func _ready() -> void:
	Settings.persist = false
	InputRouter.simulated = true
	var world: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(world)
	await get_tree().physics_frame
	var seats: Array[Node] = world.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return n is Seat)
	probe = MeshProbe.new(world)
	add_child(probe)
	for n: Node in seats:
		probe.feel(AABB((n as Seat).global_position - Vector3(1.4, 1.7, 1.4), Vector3(2.8, 2.6, 2.8)))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var out: SeatShapes = SeatShapes.new()
	for n: Node in seats:
		var s: Seat = n as Seat
		var shape: Dictionary = _measure(s.eye_position(), s.facing_yaw())
		out.shapes[SeatShapes.key(s.eye_position())] = shape
		var line: PackedStringArray = PackedStringArray()
		for h: float in shape["heights"]:
			line.append("%.2f" % h if is_finite(h) else "-")
		print("%s/%s %s back %.2f %.2f arms %s %s\n   %s" % [s.get_parent().name, s.name, s.global_position.snappedf(0.01), shape["back_low"], shape["back_high"], shape["arm_left"], shape["arm_right"], " ".join(line)])
	var err: Error = ResourceSaver.save(out, "res://models/person/seats.res")
	print("%d seats, %d meshes, %s" % [out.shapes.size(), probe.count(), error_string(err)])
	get_tree().quit()

func _soft(eye: Vector3) -> bool:
	var hit: Dictionary = probe.ray(eye + Vector3.DOWN * 0.3, eye + Vector3.DOWN * 1.5)
	var what: String = probe.model_of(hit).get_file().to_lower() + " " + probe.material_of(hit).to_lower()
	return SOFT.any(func(w: String) -> bool: return w in what)

func _drop(from: Vector3, eye: Vector3, reach: float) -> float:
	var hit: Dictionary = probe.ray(from, from + Vector3.DOWN * reach)
	return (hit["position"] as Vector3).y - eye.y if not hit.is_empty() else INF

func _measure(eye: Vector3, yaw: float) -> Dictionary:
	var way: Vector3 = Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var left: Vector3 = Vector3.UP.cross(way)
	var heights: PackedFloat32Array = PackedFloat32Array()
	for i: int in STEPS:
		var some: Array[float] = []
		for x: float in [-0.12, -0.05, 0.05, 0.12]:
			some.append(_drop(eye + way * (SeatShapes.FIRST + i * SeatShapes.STEP) + left * x + Vector3.DOWN * 0.22, eye, 1.5))
		some.sort()
		heights.append((some[1] + some[2]) * 0.5)
	var under: Array[float] = []
	for i: int in range(5, 10):
		under.append(heights[i])
	under.sort()
	var top: float = under[2] if is_finite(under[2]) else -0.7
	var shape: Dictionary = {"heights": heights, "soft": _soft(eye)}
	for part: Array in [["back_low", 0.20], ["back_high", 0.46]]:
		var some: Array[float] = []
		for x: float in [-0.10, 0.0, 0.10]:
			var from: Vector3 = Vector3(eye.x, eye.y + top + part[1], eye.z) + way * 0.10 + left * x
			var hit: Dictionary = probe.ray(from, from - way * 0.95)
			some.append(-(hit["position"] as Vector3 - eye).dot(way) if not hit.is_empty() else 9.0)
		some.sort()
		shape[part[0]] = some[1]
	for part: Array in [["arm_left", 1.0], ["arm_right", -1.0]]:
		shape[part[0]] = Vector3(INF, 0.0, 0.0)
		for i: int in range(6, 17):
			var x: float = i * 0.03 * part[1]
			var h: float = _drop(eye + way * 0.12 + left * x + Vector3.UP * (top + 0.42), eye, 0.8)
			var h2: float = _drop(eye + way * 0.0 + left * x + Vector3.UP * (top + 0.42), eye, 0.8)
			if is_finite(h) and h - top > 0.10 and absf(h - h2) < 0.10:
				# How far forward it goes before it ends or curls away.
				var end: float = 0.12
				while end < 0.60 and absf(_drop(eye + way * (end + 0.03) + left * (x + 0.02 * part[1]) + Vector3.UP * (top + 0.42), eye, 0.8) - h) < 0.06:
					end += 0.03
				shape[part[0]] = Vector3(x + 0.035 * part[1], h, end)
				break
	return shape
