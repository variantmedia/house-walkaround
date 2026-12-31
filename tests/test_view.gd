extends TestCase
## The view of her in the tight places: the stairs, the tops of them, and behind the bar.

var place: Node3D
var p: Player

func before_each() -> void:
	InputRouter.clear_simulation()
	if place == null:
		place = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		get_tree().root.add_child.call_deferred(place)
		await frames(3)
		p = place.get_node(^"Player") as Player

func _put(at: Vector3, yaw: float) -> void:
	p.teleport(at, yaw)
	await frames(40)

## Walks from one place to another and says how the view did: the nearest it came to her, the share of frames in which
## she had begun to fade, and the most it moved in a frame beyond her own movement.
func _walk(from: Vector3, to: Vector3, on: int = 0) -> Vector3:
	var way: Vector3 = ((to - from) * Vector3(1.0, 0.0, 1.0)).normalized()
	await _put(from, atan2(-way.x, -way.z))
	var nearest: float = 9.0
	var faded: int = 0
	var all: int = 0
	var most: float = 0.0
	var was: Vector3 = p.camera.global_position
	var her_was: Vector3 = p.person.position_now()
	var after: int = on
	for i: int in 700:
		var there: bool = (to - p.global_position).dot(way) < 0.1
		if there:
			after -= 1
			if after < 0:
				break
		InputRouter.sim_move = Vector2.ZERO if there else Vector2(0, 0.7)
		await get_tree().process_frame
		var gap: float = p.person.distance_to_view(p.camera.global_position)
		nearest = minf(nearest, gap)
		faded += 1 if p.person.ghost > 0.1 else 0
		all += 1
		most = maxf(most, (p.camera.global_position - was - (p.person.position_now() - her_was)).length())
		was = p.camera.global_position
		her_was = p.person.position_now()
	InputRouter.clear_simulation()
	return Vector3(nearest, float(faded) / all, most)

func test_stairs_leave_room() -> void:
	for f: Array in [["the cottage stairs", Vector3(-3.45, 0.65, -6.15), Vector3(-3.45, 3.55, -1.9)], ["the annex stairs", Vector3(4.9, 0.1, -9.38), Vector3(10.1, 3.05, -9.38)]]:
		for down: bool in [false, true]:
			var r: Vector3 = await _walk(f[2] if down else f[1], f[1] if down else f[2], 60)
			var what: String = "%s %s" % ["down" if down else "up", f[0]]
			check(r.x > 0.45, "%s: the view came to %.2f m from her" % [what, r.x])
			check(r.y < 0.04, "%s: she was fading for %.0f%% of the way" % [what, r.y * 100.0])
			check(r.z < 0.16, "%s: the view jumped %.2f m in a frame" % [what, r.z])

func test_behind_the_bar() -> void:
	for f: Array in [[Vector3(5.05, 3.05, -3.9), Vector3(5.05, 3.05, -5.7)], [Vector3(5.05, 3.05, -5.7), Vector3(5.05, 3.05, -3.9)]]:
		var r: Vector3 = await _walk(f[0], f[1], 60)
		check(r.x > 1.6 and r.z < 0.16, "behind the bar: %.2f m from her at the nearest, and %.2f m in a frame" % [r.x, r.z])
	for turn: int in 8:
		await _put(Vector3(5.05, 3.05, -4.9), turn * PI / 4.0)
		await frames(60)
		var gap: float = p.person.distance_to_view(p.camera.global_position)
		check(gap > 0.6 and p.person.ghost < 0.05, "behind the bar, turned %d: the view is %.2f m from her and she is %.0f%% gone" % [turn * 45, gap, p.person.ghost * 100.0])
		var head: float = p.camera.unproject_position(p.person.eyes()).x / p.camera.get_viewport().get_visible_rect().size.x
		check(head > 0.0 and head < 1.0, "behind the bar, turned %d: her head is at %.2f of the picture" % [turn * 45, head])

## The front door stands open behind the view when she has just come in and looks round to the fire.
func test_inside_the_open_door() -> void:
	var door: Door = null
	for d: Node in get_tree().get_nodes_in_group(&"doors"):
		if d.name == &"FrontDoor":
			door = d as Door
	await _put(Vector3(-0.8, 0.62, -1.85), 0.0)
	door.interact(p)
	await frames(150)
	# There, back again, and there.
	for way: float in [-1.0, 1.0, -1.0]:
		var hidden: int = 0
		var most: float = 0.0
		var was: Vector3 = p.camera.global_position
		for i: int in 126:
			if i < 36:
				p.rotation.y += deg_to_rad(45.0) / 36.0 * way
			await frames(1)
			hidden += _hidden()
			most = maxf(most, p.camera.global_position.distance_to(was))
			was = p.camera.global_position
		check(hidden == 0, "turning %s, the door hides her for %d frames" % ["right" if way < 0.0 else "left", hidden])
		check(most < 0.42, "turning %s, the view jumped %.2f m in a frame" % ["right" if way < 0.0 else "left", most])
	var head: float = p.camera.unproject_position(p.person.eyes()).x / p.camera.get_viewport().get_visible_rect().size.x
	check(head > 0.1 and head < 0.9 and p.person.ghost < 0.1, "her head is at %.2f of the picture and she is %.0f%% gone" % [head, p.person.ghost * 100.0])
	door.interact(p)
	await frames(120)

func _hidden() -> int:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p.person.eyes(), p.camera.global_position, 1, [p.get_rid()])
	return 0 if p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty() else 1
