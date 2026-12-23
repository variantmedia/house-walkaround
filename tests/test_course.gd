class_name TestCourse
extends Node3D
## Grey-box course for the controller: floor, stairs, ramp, pool, slide, seat, door.
## Open tests/test_course.tscn in the editor and press F6 to walk it by hand.

var player: Player
var pool: WaterVolume
var slide: Waterslide
var seat: Seat
var door: Door

func _ready() -> void:
	# Floor pieces around a 8 x 10 m pool at x 6..14, z -5..5.
	_box(Vector3(-4, -0.5, 0), Vector3(20, 1, 40))
	_box(Vector3(17, -0.5, 0), Vector3(6, 1, 40))
	_box(Vector3(10, -0.5, -12.5), Vector3(8, 1, 15))
	_box(Vector3(10, -0.5, 12.5), Vector3(8, 1, 15))
	_box(Vector3(10, -3.5, 0), Vector3(8, 1, 10))
	for wall: Array in [[Vector3(5.9, -2, 0), Vector3(0.2, 3, 10)], [Vector3(14.1, -2, 0), Vector3(0.2, 3, 10)],
			[Vector3(10, -2, -5.1), Vector3(8, 3, 0.2)], [Vector3(10, -2, 5.1), Vector3(8, 3, 0.2)]]:
		_box(wall[0], wall[1])
	# Entry steps at the z = 5 end, 0.3 m each.
	for i: int in 8:
		_box(Vector3(8, -0.3 * (i + 1) - 0.5, 4.75 - i * 0.5), Vector3(3, 1.0, 0.5))
	pool = WaterVolume.new()
	pool.outline = PackedVector2Array([Vector2(6, -5), Vector2(14, -5), Vector2(14, 5), Vector2(6, 5)])
	pool.depth = 3.0
	pool.position.y = -0.12
	add_child(pool)
	# Stairs: 12 risers of 0.18 going -Z from z = -4 at x = -6.
	for i: int in 12:
		_box(Vector3(-6, 0.18 * (i + 1) - 0.5, -4.15 - i * 0.3), Vector3(2, 1, 0.3))
	_box(Vector3(-6, 1.66, -9.6), Vector3(4, 1, 4))
	# Ramp of 30 degrees at x = -10.
	var ramp: StaticBody3D = _box(Vector3(-10, 1.0, -7), Vector3(2, 0.2, 6))
	ramp.rotation.x = deg_to_rad(30.0)
	# A wall that must stop the player.
	_box(Vector3(0, 1.5, -10), Vector3(6, 3, 0.3))
	slide = Waterslide.new()
	var c: Curve3D = Curve3D.new()
	c.add_point(Vector3(18, 3.2, 8), Vector3.ZERO, Vector3(0, -0.2, -1.5))
	c.add_point(Vector3(17, 1.8, 2), Vector3(0.5, 0.4, 1.5), Vector3(-0.5, -0.4, -1.5))
	c.add_point(Vector3(13.2, 0.15, 0), Vector3(1.5, 0.3, 0), Vector3.ZERO)
	slide.curve = c
	add_child(slide)
	seat = Seat.new()
	seat.collision_layer = 2
	seat.position = Vector3(-2, 1.1, 6)
	seat.exit_offset = Vector3(0, -1.05, -0.9)
	_collider(seat, Vector3(0.7, 0.9, 0.7))
	add_child(seat)
	door = Door.new()
	door.collision_layer = 3
	door.position = Vector3(3, 0, 8)
	var cs: CollisionShape3D = _collider(door, Vector3(1, 2.1, 0.06))
	cs.position = Vector3(0.5, 1.05, 0)
	add_child(door)
	player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	player.position = Vector3(0, 0.05, 0)
	add_child(player)

func _collider(parent: Node3D, size: Vector3) -> CollisionShape3D:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var b: BoxShape3D = BoxShape3D.new()
	b.size = size
	cs.shape = b
	parent.add_child(cs)
	return cs

func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = at
	_collider(body, size)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var m: BoxMesh = BoxMesh.new()
	m.size = size
	mi.mesh = m
	body.add_child(mi)
	add_child(body)
	return body
