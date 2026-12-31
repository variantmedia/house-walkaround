class_name Person
extends Node3D
## The woman you walk about as. The Player decides where she is and what she is doing;
## this makes a body do it: how she walks there, where each foot lands, what her hands reach for,
## what she looks at, and what she gets up to when you leave her standing.
##
## It runs once a drawn frame, after the Player, and never moves the Player.

enum Mode { GROUND, AIR, SWIM, SLIDE, SEAT, CLIMB }
enum Sit { COMING, LOWERING, SAT, RISING }

## A foot has come down. where: on the ground. pace: metres a second.
signal foot_down(where: Vector3, left: bool, pace: float)

const REST_PELVIS: float = 0.874
const LOWER_TIME: float = 1.15
## How much further a cushion lets her down than a board does.
const SINKS: float = 0.035
## How far through sitting down her weight arrives.
const LANDS: float = 0.80
const RISE_TIME: float = 0.95
const CLIMB_TIME: float = 1.35
const REACH_BEFORE: float = 0.26
const TURN_KNOB: float = 0.18
## She goes with a door as far as this much more of a lean than it took to reach it, in radians, and then lets go.
const DOOR_LEAN: float = 0.07
const LET_GO: float = 0.42
## Her hand on a rail is this far ahead of her, and holds on for about this much of the way before it moves up.
## As far as she will step to lean on something, and turn to it.
const LEAN_STEP: float = 0.50
const LEAN_TURN: float = 1.15
const RAIL_LEAD: float = 0.20
const RAIL_HOLD: float = 0.50
## Things she can do with nothing else to do: clip -> how long she must have stood first.
const HABITS: Dictionary[StringName, float] = {&"hair": 8.0, &"hair2": 14.0, &"folded": 10.0, &"hips": 12.0, &"wait": 9.0, &"stretch": 32.0, &"yawn": 45.0}
## Habits captured from someone standing on their left leg.
const LEFT_LEG: Array[StringName] = [&"folded", &"hips", &"wait", &"yawn"]
## What her arms do while she stands and nothing else is going on.
enum Arms { HANG, CLASP, WRIST }
const CHILLS: Array[StringName] = [&"cold", &"cold2", &"rub"]

@export var bank: MotionBank
@export var seats: SeatShapes

var body: PersonBody
var gait: PersonGait
var grips: PersonGrip
var poses: PersonPoses
var weight: PersonWeight = PersonWeight.new()
var leans: PersonLean
## Finds what her body touches, and makes it give way.
var touch: PersonTouch
var hands: PersonReach
var hair: PersonHair
var cloth: PersonCloth
var face: PersonFace
var things: PersonThings
var mode: Mode = Mode.GROUND
## Which way she faces, as a Godot yaw: 0 looks along -z.
var facing: float = 0.0
## 0 to 1: how much of her the camera should see through. The camera sets it.
var ghost: float = 0.0
## 1 soaked, 0 dry; and how far up her the water came.
var soak: float = 0.0
var soak_line: float = -1.0
var warmth: float = 0.0
## How far the view has come round for a portrait, 0 to 1. She watches the fire, and once in a while whoever is there.
var posing: float = 0.0
var exertion: float = 0.0
## Everything she might warm herself at, look at or lean on is found once.
var fires: Array[Node3D] = []

var _player: Player
var _meshes: Array[MeshInstance3D] = []
## The cup or book in her hand while you look through her eyes.
var _unseen: Thing
var shadow: PersonShadow
## Which version of her is drawn, and how much of it.
var look: PersonLook
## The Simple version of her, from Settings: fewer triangles, nothing that only shows close to.
var simple: bool = false
var _shade: FootShade
var _locals: Array[Quaternion] = []
var _take: Array[Quaternion] = []
var _last: Array[Quaternion] = []
var _carry: Array[Quaternion] = []
var _carry_root: Vector3 = Vector3.ZERO
var _carry_left: float = 0.0
var _carry_time: float = 0.35
var _carry_new: bool = false
var _last_root: Vector3 = Vector3.INF
var _at: Vector3 = Vector3.ZERO
## Where the Player is, for her: she may stand a step to the side of that, against something.
var _base: Vector3 = Vector3.ZERO
var _aside: Vector3 = Vector3.ZERO
var _figure: Transform3D = Transform3D.IDENTITY
var _velocity: Vector3 = Vector3.ZERO
var _was_velocity: Vector3 = Vector3.ZERO
var _push: Vector3 = Vector3.ZERO
var _spin: float = 0.0
var _time: float = 0.0
var _mode_time: float = 0.0
var _idle: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _landing: float = 0.0
var _landing_speed: float = 0.0
var _crouch: float = 0.0
var _breathed: bool = false
var _breath: float = 0.0
var _shiver: float = 0.0
var _fall_rise: float = 0.0
var _stair_clock: int = 0
var _stair_goal: float = 0.0
var _under: float = 0.0
var _going: float = 0.0
var _tip: float = 0.0
var _stroke: float = 0.0
var _swim_roll: float = 0.0
var _swim_yaw_rate: float = 0.0
var _thrill: float = 0.0
var _sway: float = 0.0
var _steep: float = 0.0
var _habit: StringName = &""
var _last_habit: StringName = &""
var _habit_at: float = 0.0
var _habit_in: float = 0.0
var _next_habit: float = 7.0
var _next_shift: float = 5.0
var _weight_goal: float = 0.8
var _weight_speed: float = 0.0
var _contacts: Contacts
## The stair rail she has a hand on, which hand, how firmly, and where on it.
var _rail: int = -1
var _rail_hand: int = 0
var _rail_in: float = 0.0
var _rail_at: Vector3 = Vector3.ZERO
var _rail_heading: float = 1.0
## What she is leaning on or on her way to, how far her weight is on it, and whether she is done with it.
var _lean: PersonLean.Plan
var _lean_in: float = 0.0
var _lean_over: bool = false
var _lean_until: float = 0.0
var _lean_crossed: bool = false
var _next_lean: float = 4.0
var _next_cross: float = 0.0
var _in_house: bool = false
var _spun: float = 0.0
var _arms_at: Arms = Arms.HANG
var _arms_next: Arms = Arms.HANG
var _arms_in: float = 0.0
var _arms_side: int = 0
var _settled_by: float = 0.0
var _bank_hips: PackedInt32Array = PackedInt32Array()
var _look: Vector2 = Vector2.ZERO
var _look_speed: Vector2 = Vector2.ZERO
var _glance: Vector3 = Vector3.INF
var _glance_left: float = 0.0
var _next_glance: float = 3.0
var _sights: Array[Node3D] = []
## The fire that shows in her eyes: where, and how high it burns.
var _flames: Vector3 = Vector3.ZERO
var _glow: float = 0.0
var _warm_hands: float = 0.0
var _gesture: Dictionary = {}
var _brush: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _brush_at: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _hand_now: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var _seat: Seat
var _sit: Sit = Sit.COMING
var _sit_t: float = 0.0
var _plan: Dictionary = {}
var _plan_now: Dictionary = {}
var _path: PackedVector3Array = PackedVector3Array()
## Climbing over something on the way, such as the rim of the tub.
var _over: bool = false
var _seat_yaw: float = 0.0
## Where she still has to climb out to once she is up, or nowhere.
var _after: Vector3 = Vector3.INF
var _seat_habit: int = 0
var _next_seat_habit: float = 9.0
## Seconds since she began to settle into another way of sitting.
var _settling: float = 0.0
var _climb_from: Vector3 = Vector3.ZERO
var _climb_to: Vector3 = Vector3.ZERO
var _climb_edge: Vector3 = Vector3.ZERO
var _drips: GPUParticles3D
var _zones: LightZones
var _air: Vector3 = Vector3.ZERO
var _poker: Node3D
var _query: PhysicsRayQueryParameters3D

func _ready() -> void:
	_player = get_parent() as Player
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rng.randomize()
	var skeleton: Skeleton3D = find_children("*", "Skeleton3D", true, false)[0]
	look = PersonLook.new($Figure)
	look.wear(int(Settings.graphics.get("person", 1)) != 0)
	_meshes = look.meshes
	body = PersonBody.new(skeleton, bank)
	gait = PersonGait.new(body, ground_at)
	grips = PersonGrip.new(body)
	# The one that takes a moment to work out.
	for k: int in 2:
		grips.find(k, &"pull", 0.0136, Vector3.ZERO)
	_contacts = Contacts.of_house()
	leans = PersonLean.new(body, grips)
	leans.trim = PersonLean.CLOSER if look.fine else 0.0
	if TouchWorld.current != null:
		gait.soles = PersonSoles.new(body)
	touch = PersonTouch.new(body)
	touch.soles = gait.soles
	touch.dress(look.fine)
	hands = PersonReach.new(body, touch)
	gait.on_step = _on_foot_down
	poses = PersonPoses.new(body)
	hair = PersonHair.new(body)
	cloth = PersonCloth.new(body)
	face = PersonFace.new(_meshes)
	things = PersonThings.new(self)
	shadow = PersonShadow.new(skeleton, _meshes, look.fine)
	add_child(shadow)
	_shade = FootShade.new()
	add_child(_shade)
	Settings.changed.connect(_apply_detail)
	_apply_detail()
	for list: Array in [_locals, _take, _last, _carry]:
		for i: int in bank.bones.size():
			list.append(Quaternion.IDENTITY)
	for b: String in ["pelvis", "spine1", "thigh_l", "thigh_r"]:
		_bank_hips.append(bank.bones.find(b))
	_drips = get_node_or_null(^"Drips")
	_poker = get_node_or_null(^"Poker")
	_query = PhysicsRayQueryParameters3D.new()
	_query.collision_mask = 1
	if _player != null:
		_player.state_changed.connect(_on_state)
		_player.landed.connect(_on_landed)
		_player.splashed.connect(func(_s: float) -> void: face.blink())
	_find_sights.call_deferred()
	snap()

func _apply_detail() -> void:
	simple = int(Settings.graphics.get("person", 1)) == 0
	if look.wear(not simple):
		face.fit(_meshes)
		touch.dress(look.fine)
		shadow.wear(_meshes, look.fine)
	face.fine = look.fine
	leans.trim = PersonLean.CLOSER if look.fine else 0.0
	look.settle()
	if simple:
		for m: MeshInstance3D in _meshes:
			m.lod_bias = 1.6 if m.name == &"Hair" or m.name == &"Lash" else 0.5
	shadow.plain(simple)

func _find_sights() -> void:
	var root: Node = _player.get_parent() if _player != null else get_tree().root
	_in_house = root.has_node(^"Cottage")
	_zones = root.get_node_or_null(^"LightZones") as LightZones
	for n: Node in root.find_children("*", "Node3D", true, false):
		if n is Fireplace:
			fires.append(n as Node3D)
			_sights.append(n as Node3D)
		elif n is HousePlant or n is Lamp or n is Seat or n is Door:
			_sights.append(n as Node3D)

## Puts her where the Player is, at once and at ease. For spawning and teleports.
func snap() -> void:
	if _player == null:
		return
	_at = _player.global_position
	things.drop()
	_stand_free()
	facing = _player.global_rotation.y
	_velocity = Vector3.ZERO
	weight.still()
	_was_velocity = Vector3.ZERO
	_push = Vector3.ZERO
	_carry_left = 0.0
	_last_root = Vector3.INF
	_idle = 0.0
	_gesture = {}
	if TouchWorld.current != null:
		TouchWorld.current.be_ready(_at)
	touch.snap()
	_figure = _stand_frame()
	gait.reset(_figure)
	hair.wake()
	cloth.wake()

func _stand_frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, facing + PI), _at)

# --- What the Player tells her ----------------------------------------------

func _on_state(next: StringName) -> void:
	match next:
		&"Falling":
			_become(Mode.AIR, 0.22)
		&"SurfaceSwimming", &"Underwater":
			if mode != Mode.SWIM:
				_become(Mode.SWIM, 0.55)
		&"SlideRiding":
			_become(Mode.SLIDE, 0.6)
		&"Seated":
			_become(Mode.SEAT, 0.2)
		_:
			things.drop()
			if mode == Mode.SEAT and _sit != Sit.COMING:
				_after = _player.global_position if seat_is_wet(_seat.eye_position()) else Vector3.INF
				if _sit != Sit.RISING:
					_sit = Sit.RISING
					carry(0.25)
					_sit_t = minf(_sit_t, 1.0)
			elif mode != Mode.CLIMB:
				_become(Mode.GROUND, 0.30)

func _become(next: Mode, over: float) -> void:
	if next == mode:
		return
	if next == Mode.GROUND:
		if mode == Mode.AIR or mode == Mode.SWIM or mode == Mode.SLIDE:
			facing = _yaw_of(_player.velocity) if Vector2(_player.velocity.x, _player.velocity.z).length() > 0.5 else facing
		_at = _player.global_position
		_stand_free()
		_figure = _stand_frame()
		gait.reset(_figure)
	else:
		_stand_free()
	mode = next
	_mode_time = 0.0
	_idle = 0.0
	_habit = &""
	if next != Mode.SEAT:
		_seat = null
	carry(over)

## Blends out of whatever pose she is in over the next moments.
func carry(over: float) -> void:
	_carry_left = over
	_carry_time = over
	_carry_new = true

func _on_landed(speed: float) -> void:
	_landing = 0.0
	_landing_speed = speed

func _on_foot_down(k: int, where: Vector3) -> void:
	foot_down.emit(where, k == 0, Vector2(_velocity.x, _velocity.z).length())

## Reaches out and touches something. point: where, or a Callable that says where from moment to moment.
## Returns how long until her hand is there.
func reach(point: Variant, kind: StringName, hold: float = 0.35, thing: Dictionary = {}) -> float:
	var there: Vector3 = point.call() if point is Callable else point
	var local: Vector3 = _figure.affine_inverse() * there
	# Right-handed, unless it is well over to her left.
	var k: int = 0 if local.x > 0.10 else 1
	if kind == &"poke":
		k = 1
	var low: float = clampf((0.80 - local.y) / 0.8, 0.0, 1.0)
	var before: float = REACH_BEFORE + 0.22 * low
	# A knob has to be turned first.
	if not thing.is_empty():
		before += TURN_KNOB if thing["kind"] == &"knob" else 0.06
	_gesture = {"point": point, "kind": kind, "hand": k, "time": 0.0, "before": before, "hold": hold, "after": 0.42 + 0.2 * low, "both": kind == &"push", "thing": thing}
	_habit = &""
	_idle = 0.0
	return before

## The mug, glass or book that stands within her reach where she sits, or null.
func thing_here() -> Thing:
	if mode != Mode.SEAT or _seat == null or Things.current == null:
		return null
	return Things.current.at_seat(_seat.eye_position())

func pick_up() -> void:
	var what: Thing = thing_here()
	if what == null or not is_sat() or things.doing != PersonThings.Do.NOTHING:
		return
	# Both hands free, and her knees where a book can lie.
	make_comfortable(0, _rng.randi() % 3)
	if not what.is_cup():
		_plan["lean"] = float(_plan["lean"]) * 0.75
		_plan["slump"] = 0.26
	things.pick_up(what)

func frame() -> Transform3D:
	return _figure

## Rising from a chair or climbing out takes a moment, and she cannot walk off in the middle of it.
func busy() -> bool:
	return mode == Mode.CLIMB or (mode == Mode.SEAT and _sit == Sit.RISING and (_sit_t > 0.25 or _after.is_finite()))

func is_sat() -> bool:
	return mode == Mode.SEAT and _sit == Sit.SAT

func position_now() -> Vector3:
	return _at

func speed_now() -> float:
	return _velocity.length()

## Which way a foot points: turn this far round from +z.
func foot_yaw(k: int) -> float:
	return gait.feet[k].yaw

## Which way her face points.
func face_way() -> Vector3:
	return _figure.basis * (body.way(&"head") * Vector3.BACK)

func eyes() -> Vector3:
	return _figure * (body.at(&"head") + body.way(&"head") * Vector3(0.0, 0.034, 0.09))

## From swimming at the edge to standing on it.
func climb(from: Vector3, to: Vector3) -> void:
	_climb_from = from
	_climb_to = to
	facing = _yaw_of(to - from)
	var ahead: Vector3 = Vector3(to.x - from.x, 0.0, to.z - from.z).normalized()
	_climb_edge = to - ahead * 0.30
	for i: int in 12:
		var probe: Vector3 = to - ahead * (0.05 * i)
		var hit: Dictionary = ground_at(Vector3(probe.x, to.y, probe.z))
		if hit.is_empty() or absf(float(hit["y"]) - to.y) > 0.08:
			break
		_climb_edge = probe
	_become(Mode.CLIMB, 0.35)

# --- Every frame --------------------------------------------------------------

func _process(delta: float) -> void:
	if _player == null:
		return
	delta = minf(delta, 0.05)
	_time += delta
	_mode_time += delta
	_follow(delta)
	_moods(delta)
	match mode:
		Mode.GROUND:
			_on_ground(delta)
		Mode.AIR:
			_in_air(delta)
		Mode.SWIM:
			_in_water(delta)
		Mode.SLIDE:
			_on_slide(delta)
		Mode.SEAT:
			_on_seat(delta)
		Mode.CLIMB:
			_climbing(delta)
	_finish(delta)

func _follow(delta: float) -> void:
	var t: Transform3D = _player.get_global_transform_interpolated()
	var want: Vector3 = t.origin + Vector3.UP * _player.step_offset() - _player.step_lead()
	_was_velocity = _velocity
	if mode == Mode.SEAT or mode == Mode.CLIMB:
		return
	var moved: Vector3 = want - _base
	if moved.length() > 1.6:
		_at = want
		_stand_free()
		facing = _player.global_rotation.y
		_velocity = Vector3.ZERO
		weight.still()
		_carry_left = 0.0
		_last_root = Vector3.INF
		_figure = _stand_frame()
		gait.reset(_figure)
		hair.wake()
		cloth.wake()
		return
	if mode == Mode.GROUND:
		# The ramp she is moved along lies well above the treads where it is steep.
		var climb_: float = _contacts.climb_at(want, want.y - 0.1)
		if is_finite(climb_):
			want.y = climb_
		# Stairs are a series of steps to her feet, but a slope to the rest of her.
		want.y = lerpf(_base.y, want.y, 1.0 - exp(-15.0 * delta))
		moved.y = want.y - _base.y
	_base = want
	_at = _base + _aside
	var now: Vector3 = moved / maxf(delta, 1e-4)
	_velocity = _velocity.lerp(now.limit_length(12.0), 1.0 - exp(-22.0 * delta))
	_push = _push.lerp(((_velocity - _was_velocity) / maxf(delta, 1e-4)).limit_length(14.0), 1.0 - exp(-9.0 * delta))

func _yaw_of(way: Vector3) -> float:
	return atan2(-way.x, -way.z)

func _turn_to(yaw: float, rate: float, most: float, delta: float) -> void:
	var gap: float = wrapf(yaw - facing, -PI, PI)
	var step: float = clampf(gap * (1.0 - exp(-rate * delta)), -most * delta, most * delta)
	facing = wrapf(facing + step, -PI, PI)
	_spin = lerpf(_spin, step / maxf(delta, 1e-4), 1.0 - exp(-12.0 * delta))

## The ground under a place, looking from a little above it.
func ground_at(at: Vector3) -> Dictionary:
	_query.from = at + Vector3.UP * 0.55
	_query.to = at + Vector3.DOWN * 0.75
	_query.exclude = [_player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_query)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.3:
		return {}
	# Stairs are a ramp to walk on. Her feet go on the treads, and on the floor before them, which lies under the ramp.
	if (hit["normal"] as Vector3).y < 0.96:
		var high: Vector3 = hit["position"]
		var tread: float = _contacts.tread_at(at, high.y)
		if is_finite(tread):
			return {"y": tread, "normal": Vector3.UP}
		if _contacts.before_flight(at, high.y):
			_query.from = high + Vector3.DOWN * 0.01
			_query.to = high + Vector3.DOWN * 0.30
			var under: Dictionary = get_world_3d().direct_space_state.intersect_ray(_query)
			if not under.is_empty() and (under["normal"] as Vector3).y > 0.9:
				hit = under
	return {"y": (hit["position"] as Vector3).y, "normal": hit["normal"]}

# --- On her feet ----------------------------------------------------------------

## 0 on the flat, 1 on stairs. The Player slows for it.
func on_stairs() -> float:
	return gait.stair if mode == Mode.GROUND else 0.0

## Looks along her way for treads, and measures one.
func _read_stairs(flat: Vector3, delta: float) -> void:
	_stair_clock += 1
	if _stair_clock % 4 == 0:
		_stair_goal = 0.0
		if flat.length() > 0.3:
			var way: Vector3 = flat.normalized()
			var deep: float = _contacts.treads_ahead(_at, _at.y, way)
			if deep > 0.0:
				_stair_goal = 1.0
				gait.tread = lerpf(gait.tread, deep, 0.5)
				way = Vector3.ZERO
			var last: float = _at.y
			var edges: PackedFloat32Array = PackedFloat32Array()
			var turns: float = 0.0
			for i: int in (23 if way != Vector3.ZERO else 0):
				var d: float = -0.30 + 0.05 * i
				var hit: Dictionary = ground_at(Vector3(_at.x, last if i > 0 else _at.y, _at.z) + way * d)
				if hit.is_empty():
					break
				var h: float = hit["y"]
				if i > 0 and absf(h - last) > 0.09 and absf(h - last) < 0.30:
					edges.append(d)
					turns += signf(h - last)
				last = h
			if edges.size() >= 2 and absf(turns) == edges.size():
				_stair_goal = 1.0
				gait.tread = clampf(lerpf(gait.tread, (edges[-1] - edges[0]) / (edges.size() - 1), 0.5), 0.20, 0.42)
	gait.stair = move_toward(gait.stair, _stair_goal, delta * 4.0)

func _on_ground(delta: float) -> void:
	var flat: Vector3 = Vector3(_velocity.x, 0.0, _velocity.z)
	var speed: float = flat.length()
	_read_stairs(flat, delta)
	_find_a_lean(speed, delta)
	if _player.backing_off() and not _gesture.is_empty():
		_turn_to(_yaw_of(_gesture_point() - _at), 5.0, 2.5, delta)
		_idle = 0.0
	elif speed > 0.25:
		_turn_to(_yaw_of(flat), 11.0, 8.5, delta)
		_idle = 0.0
	else:
		_idle += delta
		_spin = lerpf(_spin, 0.0, 1.0 - exp(-8.0 * delta))
		var fire: Node3D = near_fire(2.3)
		if _lean != null and not _lean_over:
			_turn_to(_lean.yaw, 5.0, 2.2, delta)
		elif not _gesture.is_empty() and not _door_moves():
			var there: Vector3 = _gesture_point() - _at
			if absf(wrapf(_yaw_of(there) - facing, -PI, PI)) > 0.65:
				_turn_to(_yaw_of(there), 7.0, 5.0, delta)
		elif fire != null and _idle > 2.0 and warmth > 0.1:
			_turn_to(_yaw_of(fire_heart(fire) - _at), 2.5, 2.2, delta)
	_figure = _stand_frame()
	_walk_pose(speed, delta)
	_carry_over(delta)
	gait.place_feet(_figure, flat, delta)
	_arms(delta)

## Everything above the ankles, for standing and walking alike.
func _walk_pose(speed: float, delta: float) -> void:
	gait.stand_clip = &"stand"
	var root: Vector3 = gait.pose(speed, delta, _locals)
	root = _habits(root, delta)
	var still: float = 1.0 - gait.moving
	_level_hips(still)
	weight.step(_velocity * (1.0 - gait.stair), _was_velocity * (1.0 - gait.stair), _spin, _spun, delta)
	_spun = _spin
	body.compose(_locals, root)
	# Weight goes across to the other leg as a body does: it gathers, passes over and settles.
	_weight_speed += ((_weight_goal - gait.weight) * 9.0 - _weight_speed * 4.9) * delta
	gait.weight += _weight_speed * delta
	_at_ease(gait.weight * still, still)
	# Into bends, against pushes and up slopes.
	var inverse: Basis = _figure.basis.inverse()
	var push: Vector3 = inverse * _push
	var tip: Quaternion = Quaternion(Vector3.RIGHT, clampf(push.z * 0.009, -0.08, 0.08)) * Quaternion(Vector3.BACK, clampf(_spin * speed * 0.011 - push.x * 0.003, -0.13, 0.13))
	for i: int in body.pos.size():
		body.pos[i] = tip * body.pos[i]
		body.rot[i] = tip * body.rot[i]
	var slope: float = clampf(_velocity.y / maxf(speed, 0.8), -0.8, 0.8) * gait.moving
	poses.spine(0.12 * maxf(slope, 0.0) + 0.05 * minf(slope, 0.0) - 0.035 * gait.moving * (1.0 - smoothstep(1.9, 2.8, speed)))
	# What her weight does by itself: her hips run on past her feet and come back, her chest a little after them.
	var carried: Vector3 = inverse * weight.hips()
	body.shift(carried)
	var after: Vector3 = (inverse * weight.over_speed) * 0.40
	body.turn(&"spine1", Quaternion(Vector3.RIGHT, 0.16 * tanh(after.z / 0.16)) * Quaternion(Vector3.BACK, 0.09 * tanh(-after.x / 0.09)))
	body.turn(&"spine1", Quaternion(Vector3.UP, weight.shoulders() * 0.55))
	body.turn(&"spine3", Quaternion(Vector3.UP, weight.shoulders() * 0.45))
	# Shoulders lead a turn.
	body.turn(&"spine1", Quaternion(Vector3.UP, clampf(_spin * 0.045, -0.22, 0.22)))
	_crouch = lerpf(_crouch, 1.0 if _player.crouching else 0.0, 1.0 - exp(-7.0 * delta))
	if _crouch > 0.01:
		body.shift(Vector3(0.0, -0.36, -0.10) * _crouch)
		body.turn(&"pelvis", Quaternion(Vector3.RIGHT, 0.42 * _crouch))
		poses.spine(0.40 * _crouch)
		poses.nod(-0.62 * _crouch)
	gait.tall = (1.0 - _crouch) * (1.0 - smoothstep(0.0, 0.02, weight.dip))
	body.shift(Vector3.DOWN * maxf(weight.dip, 0.0))
	# Knees take up a landing.
	_landing += delta
	if _landing < 0.7 and _landing_speed > 0.8:
		var hard: float = clampf(_landing_speed / 7.0, 0.0, 1.0)
		var give: float = hard * smoothstep(0.0, 0.10, _landing) * (1.0 - smoothstep(0.14, 0.68, _landing))
		gait.tall *= 1.0 - smoothstep(0.0, 0.12, give)
		body.shift(Vector3(0.0, -0.40 * give, -0.06 * give))
		body.turn(&"pelvis", Quaternion(Vector3.RIGHT, 0.45 * give))
		poses.spine(0.30 * give)
		poses.nod(-0.45 * give)
	# Wading: arms come up out of the water and she leans on it.
	var deep: float = clampf((_player.feet_water_depth() - 0.55) / 0.6, 0.0, 1.0)
	if deep > 0.01:
		poses.spine(0.10 * deep * gait.moving)

## The actor who stood still for the captures swayed to a beat of their own. Takes that out of the hips, so that hers
## tip with her own weight, and leaves the chest above them as it was.
func _level_hips(w: float) -> void:
	if w < 0.01:
		return
	var was: Quaternion = _locals[_bank_hips[0]]
	var turned: Vector3 = Basis(was).get_euler()
	var level: Quaternion = was.slerp(Quaternion.from_euler(Vector3(turned.x * 0.5, turned.y * 0.6, 0.0)), w)
	var back: Quaternion = level.inverse() * was
	_locals[_bank_hips[0]] = level
	for i: int in range(1, 4):
		_locals[_bank_hips[i]] = back * _locals[_bank_hips[i]]

## Whether she is leaning on something or on her last steps to it, or has a hand out to something: then she means to be
## where she is, however near.
func means_to_be_near() -> bool:
	return _lean != null and not _lean_over or not _gesture.is_empty()

## The shape of someone with nowhere to be. lean: which leg carries her, -1 to 1. The hip on that side rides up and out,
## the shoulders tip the other way, the small of the back gives, and the shoulders hang.
func _at_ease(lean: float, still: float) -> void:
	var loose: float = lerpf(0.55, 1.0, still) * (1.0 - smoothstep(1.9, 3.0, _velocity.length())) * (1.0 - _shiver)
	body.shift(Vector3(0.0, 0.0, 0.020 * still))
	body.turn(&"pelvis", Quaternion(Vector3.UP, -0.10 * lean) * Quaternion(Vector3.BACK, 0.105 * lean) * Quaternion(Vector3.RIGHT, -0.045 * still))
	body.turn(&"spine1", Quaternion(Vector3.UP, 0.05 * lean) * Quaternion(Vector3.BACK, -0.075 * lean) * Quaternion(Vector3.RIGHT, -0.015 * still))
	body.turn(&"spine2", Quaternion(Vector3.UP, 0.05 * lean) * Quaternion(Vector3.BACK, -0.080 * lean) * Quaternion(Vector3.RIGHT, 0.045 * loose))
	body.turn(&"spine3", Quaternion(Vector3.RIGHT, 0.075 * loose))
	body.turn(&"neck", Quaternion(Vector3.RIGHT, 0.06 * loose))
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		body.turn(&"clavicle_l" if k == 0 else &"clavicle_r", Quaternion(Vector3.BACK, -side * 0.075 * loose) * Quaternion(Vector3.UP, -side * 0.10 * loose))

## Small things people do when nothing is asked of them.
func _habits(root: Vector3, delta: float) -> Vector3:
	if _lean != null and not _lean_over:
		return _habits_leaning(root, delta)
	if _idle < 0.4:
		gait.restless = false
	elif gait.restless and _idle > _settled_by:
		gait.restless = false
	if _idle < 0.4 or not _gesture.is_empty():
		_habit_in = move_toward(_habit_in, 0.0, delta * 3.5)
		if _habit_in <= 0.0:
			_habit = &""
		if _idle < 0.4:
			_next_habit = _rng.randf_range(6.0, 9.0)
			_next_shift = _rng.randf_range(4.0, 7.0)
			_arms_next = Arms.HANG
			gait.stood = signf(_weight_goal)
	else:
		if _idle > _next_shift:
			_next_shift = _idle + _rng.randf_range(6.0, 14.0)
			_weight_goal = -signf(_weight_goal) * _rng.randf_range(0.70, 1.0)
			# As often as not only the weight goes over; otherwise her feet find new places too.
			if _rng.randf() < 0.6 or signf(gait.stood) == -signf(_weight_goal):
				_settle_feet(signf(_weight_goal))
			if _habit == &"":
				_arms_next = [Arms.HANG, Arms.HANG, Arms.CLASP, Arms.WRIST][_rng.randi() % 4]
		if _habit == &"" and _idle > _next_habit and _warm_hands < 0.05:
			var choices: Array[StringName] = []
			if soak > 0.30 and warmth < 0.3:
				choices = CHILLS
			else:
				for h: StringName in HABITS:
					if _idle > HABITS[h]:
						choices.append(h)
			# Nobody does the same thing twice running.
			if choices.size() > 1:
				choices = choices.filter(func(h: StringName) -> bool: return h != _last_habit)
			if not choices.is_empty():
				_habit = choices[_rng.randi() % choices.size()]
				if LEFT_LEG.has(_habit):
					_weight_goal = 0.9
					_settle_feet(1.0)
				_last_habit = _habit
				_habit_at = 0.0
		elif _habit != &"":
			_habit_at += delta
			var left: float = bank.seconds(_habit) - _habit_at
			_habit_in = move_toward(_habit_in, 1.0 if left > 0.55 else 0.0, delta * 1.9)
			if left <= 0.0:
				_habit = &""
				_habit_in = 0.0
				_next_habit = _idle + _rng.randf_range(5.0, 13.0) * (0.4 if soak > 0.3 else 1.0)
	return _blend_habit(root)

func _blend_habit(root: Vector3) -> Vector3:
	if _habit == &"" or _habit_in <= 0.0:
		return root
	var w: float = smoothstep(0.0, 1.0, _habit_in)
	var there: Vector3 = bank.sample(_habit, _habit_at * MotionBank.FPS, _take)
	for i: int in _locals.size():
		_locals[i] = MotionBank.blend(_locals[i], _take[i], w)
	return root.lerp(Vector3(clampf(there.x, -0.05, 0.05), there.y, clampf(there.z, -0.04, 0.05)), w)

func _habits_leaning(root: Vector3, delta: float) -> Vector3:
	_arms_next = Arms.HANG
	gait.restless = _lean_in < 0.02
	_settled_by = _idle + 0.5
	_next_habit = _idle + 5.0
	_next_shift = _idle + 5.0
	if _lean.way == PersonLean.Way.SHOULDER:
		# She folds her arms as she did for the camera, and then keeps them so.
		if _habit != &"folded" and _lean_in > 0.0:
			_habit = &"folded"
			_habit_at = 1.5
			_habit_in = 0.0
		elif _habit == &"folded":
			_habit_at += delta
			if _habit_at > 4.8:
				_habit_at = 4.8
			_habit_in = move_toward(_habit_in, 1.0, delta * 1.6)
	else:
		_habit_in = move_toward(_habit_in, 0.0, delta * 2.0)
		if _habit_in <= 0.0:
			_habit = &""
	return _blend_habit(root)

func _settle_feet(side: float) -> void:
	gait.stood = side
	gait.stance_shift = _rng.randf_range(-1.0, 1.0)
	gait.restless = true
	_settled_by = _idle + 1.6

# --- Hands ------------------------------------------------------------------------

func _gesture_point() -> Vector3:
	var p: Variant = _gesture["point"]
	return p.call() if p is Callable else p

## Reaches, warms and brushes, on top of whatever the arms were doing.
func _arms(delta: float) -> void:
	_breathe()
	var inverse: Transform3D = _figure.affine_inverse()
	for k: int in 2:
		body.curl[k] = lerpf(body.curl[k], lerpf(0.40 + 0.05 * k, 0.62, smoothstep(2.4, 3.4, Vector2(_velocity.x, _velocity.z).length())), 1.0 - exp(-8.0 * delta))
		body.splay[k] = lerpf(body.splay[k], 0.0, 1.0 - exp(-8.0 * delta))
		body.thumb[k] = lerpf(body.thumb[k], 0.30, 1.0 - exp(-8.0 * delta))
		body.grip_in[k] = maxf(body.grip_in[k] - delta * 7.0, 0.0)
	body.ease_wrists(0.7 * (1.0 - _habit_in * 0.4))
	_hang(delta)
	_leaning(inverse, delta)
	_warming(inverse, delta)
	_brushing(inverse, delta)
	_hands_out(delta)
	_railing(inverse, delta)
	_reaching(inverse, delta)

## Arms hang from the shoulder by their own weight, all but straight, palms toward her legs. Standing about, now and then
## she holds her hands loosely in front of her, or one wrist in the other hand.
func _hang(delta: float) -> void:
	var speed: float = Vector2(_velocity.x, _velocity.z).length()
	var still: float = 1.0 - gait.moving
	var ease_: float = (1.0 - smoothstep(1.9, 2.8, speed)) * (1.0 - smoothstep(0.0, 0.8, _habit_in)) * (1.0 - _crouch * 0.7)
	if _arms_next != _arms_at:
		_arms_in = move_toward(_arms_in, 0.0, delta * (3.5 if _idle < 0.4 else 1.1))
		if _arms_in <= 0.0:
			_arms_at = _arms_next
			_arms_side = 0 if gait.weight > 0.0 else 1
	elif _arms_at != Arms.HANG:
		_arms_in = move_toward(_arms_in, 1.0, delta * 0.85)
	if ease_ < 0.01:
		_clear_hips()
		return
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		var shoulder: Vector3 = body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
		var elbow: Vector3 = body.at(&"forearm_l" if k == 0 else &"forearm_r")
		var hand: Vector3 = body.hand_of(k)
		var bent: float = (elbow - shoulder).angle_to(hand - elbow)
		# In stride the elbow opens as the arm falls back and closes as it comes through.
		var walk_bend: float = maxf(bent * 0.62, 0.36)
		var rest_bend: float = 0.44 - 0.09 * side * gait.weight
		var way: Vector3 = (hand - shoulder).normalized()
		var down: Vector3 = Vector3(side * 0.115, -1.0, 0.055 + 0.03 * sin(_time * 0.6 + side)).normalized()
		way = way.lerp(down, still * 0.85).normalized()
		var bend: float = lerpf(walk_bend, rest_bend, still)
		var wrist: Vector3 = shoulder + way * body.arm_length * cos(bend * 0.5)
		body.reach_hand(k, wrist, Vector3(side * 0.42, 0.0, -1.0), ease_, 0.0)
		var fingers: Vector3 = (body.hand_of(k) - body.at(&"forearm_l" if k == 0 else &"forearm_r")).normalized()
		body.aim_hand(k, fingers + Vector3(-side * 0.04, -0.25, 0.0), Vector3(-side, 0.0, -0.45), ease_ * lerpf(0.55, 0.85, still))
	_clear_hips()
	var w: float = smoothstep(0.0, 1.0, _arms_in) * ease_ * still
	if w > 0.003:
		if _arms_at == Arms.CLASP:
			_clasp(w)
		elif _arms_at == Arms.WRIST:
			_hold_wrist(w)

## Hands together, low in front, one lying in the other.
func _clasp(w: float) -> void:
	var hips: Vector3 = body.at(&"pelvis")
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		var over: float = 1.0 if k == _arms_side else 0.0
		body.reach_hand(k, hips + Vector3(side * 0.070, 0.050 + 0.016 * over, 0.190 + 0.030 * over), Vector3(side, -0.35, -0.55), w)
		body.aim_hand(k, Vector3(-side * 0.80, -0.55, 0.12), Vector3(-side * 0.10, 0.10, -1.0), w)
		body.curl[k] = lerpf(body.curl[k], 0.36, w)

## One arm hangs in front of her; the other hand holds it loosely by the wrist.
func _hold_wrist(w: float) -> void:
	var held: int = _arms_side
	var side: float = 1.0 if held == 0 else -1.0
	var hips: Vector3 = body.at(&"pelvis")
	body.reach_hand(held, hips + Vector3(side * 0.060, 0.020, 0.190), Vector3(side, -0.2, -0.6), w)
	body.aim_hand(held, Vector3(-side * 0.30, -0.95, 0.10), Vector3(-side * 0.25, 0.0, -1.0), w)
	body.curl[held] = lerpf(body.curl[held], 0.42, w)
	var k: int = 1 - held
	body.reach_hand(k, hips + Vector3(-side * 0.052, 0.060, 0.232), Vector3(-side, -0.4, -0.45), w)
	body.aim_hand(k, Vector3(side * 0.95, -0.25, -0.05), Vector3(0.0, -0.25, -1.0), w)
	body.curl[k] = lerpf(body.curl[k], 0.62, w)
	body.thumb[k] = lerpf(body.thumb[k], 0.45, w)

## Her jumper is thicker than the actor's suit was: keeps hanging hands off it.
func _clear_hips() -> void:
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		var hand: Vector3 = body.hand_of(k)
		var hip: Vector3 = body.at(&"pelvis")
		var out: float = (hand.x - hip.x) * side
		# Less and less as the hand rises, or it would jump there on its way up.
		var near: float = (1.0 - smoothstep(0.10, 0.30, absf(hand.z - hip.z))) * (1.0 - smoothstep(0.02, 0.30, hand.y - hip.y))
		var want: float = 0.245
		if out < want and near > 0.0:
			var by: float = (want - maxf(out, 0.0)) * near
			# The arm swings out from the shoulder: its elbow stays as bent as it was.
			var shoulder: Vector3 = body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
			var to: Vector3 = (hand + Vector3(side * by, 0.0, 0.0) - shoulder).normalized() * hand.distance_to(shoulder)
			body.reach_hand(k, shoulder + to, body.at(&"forearm_l" if k == 0 else &"forearm_r") - body.at(&"upperarm_l" if k == 0 else &"upperarm_r") + Vector3(side * 0.12, -0.1, -0.12), 1.0, 0.0)

func near_fire(within: float) -> Node3D:
	var best: Node3D = null
	for f: Node3D in fires:
		var d: float = Vector2(f.global_position.x - _at.x, f.global_position.z - _at.z).length()
		if d < within and absf(f.global_position.y - _at.y) < 1.6:
			# A hearth only warms the side it opens to; a fire pit warms all round.
			if f is Fireplace and not f is Campfire and (_at - f.global_position).dot(-f.global_basis.x) < 0.45 * d:
				continue
			within = d
			best = f
	return best

func fire_heart(fire: Node3D) -> Vector3:
	return fire.to_global((fire as Fireplace).light_home + Vector3(0.0, 0.35, 0.0)) if fire is Fireplace else fire.global_position

## Hands held out to the fire, turning over now and then.
func _warming(inverse: Transform3D, delta: float) -> void:
	var fire: Node3D = near_fire(2.3)
	var want: float = 0.0
	if fire != null and _lean == null and _idle > 2.6 and _habit == &"" and _gesture.is_empty():
		# She warms them a while, drops them, and comes back to it.
		want = 1.0 if fposmod(_idle, 26.0) < 17.0 else 0.0
	_warm_hands = move_toward(_warm_hands, want, delta * 0.9)
	if _warm_hands <= 0.0:
		return
	var w: float = smoothstep(0.0, 1.0, _warm_hands)
	var way: Vector3 = Vector3.BACK if fire == null else ((inverse * fire_heart(fire)) * Vector3(1.0, 0.0, 1.0)).normalized()
	hold_to_heat(way, w)

## Both hands toward the heat. way: level, in figure space.
func hold_to_heat(way: Vector3, w: float) -> void:
	var across: Vector3 = Vector3.UP.cross(way)
	var rub: float = smoothstep(0.35, 0.75, sin(_time * 0.42)) # part of the time she rubs them together
	var over: float = smoothstep(0.2, 0.8, sin(_time * 0.31 + 1.0))
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		var shoulder: Vector3 = body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
		var out: Vector3 = shoulder * Vector3(0.0, 1.0, 0.0) + body.at(&"spine3") * Vector3(1.0, 0.0, 1.0)
		out += way * (0.42 + 0.012 * sin(_time * 0.9 + side)) + across * side * lerpf(0.13, 0.028, rub) + Vector3.DOWN * (0.24 + 0.012 * sin(_time * 0.7 + side * 1.4))
		var slide: float = sin(_time * 9.0) * side * 0.035 * rub
		body.reach_hand(k, out + way * slide, across * side * 0.8 + Vector3.DOWN - way * 0.3, w)
		var fingers: Vector3 = (way * 0.55 + Vector3.UP * 0.75 - across * side * 0.15).lerp(way + Vector3.UP * 0.35, rub)
		var palm: Vector3 = (way * lerpf(1.0, -0.6, over) - Vector3.UP * 0.5).lerp(-across * side, rub)
		body.aim_hand(k, fingers, palm, w)
		body.curl[k] = lerpf(body.curl[k], lerpf(0.22, 0.10, rub), w)
		body.splay[k] = lerpf(body.splay[k], 0.5 * (1.0 - rub), w)

## Trails a hand through whatever is growing beside her.
func _brushing(inverse: Transform3D, delta: float) -> void:
	var want: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
	var green: Greenery = Greenery.current
	if green != null and _gesture.is_empty() and _crouch < 0.5:
		var speed: float = Vector2(_velocity.x, _velocity.z).length()
		var best: PackedFloat32Array = PackedFloat32Array([9.0, 9.0])
		if speed > 0.25 and speed < 2.6:
			for i: int in green.touching:
				var root: Vector3 = green.root_of(i)
				var tall: float = green.height_of(i)
				var top: float = root.y + maxf(tall, 0.0)
				if top < _at.y + 0.42:
					continue
				var local: Vector3 = inverse * Vector3(root.x, 0.0, root.z)
				var k: int = 0 if local.x > 0.0 else 1
				if absf(local.x) < 0.05 or absf(local.z) > 0.7 or absf(local.x) + absf(local.z) > best[k]:
					continue
				best[k] = absf(local.x) + absf(local.z)
				want[k] = 1.0
				var side: float = 1.0 if k == 0 else -1.0
				var high: float = clampf(top - _at.y - 0.06, 0.62, 1.12)
				_brush_at[k] = Vector3(side * clampf(absf(local.x), 0.36, 0.52), high, clampf(local.z + 0.05, -0.10, 0.36))
	for k: int in 2:
		_brush[k] = move_toward(_brush[k], want[k], delta * (2.8 if want[k] > 0.0 else 1.6))
		if _brush[k] <= 0.0:
			_hand_now[k] = body.hand_of(k)
			continue
		var w: float = smoothstep(0.0, 1.0, _brush[k]) * 0.92
		_hand_now[k] = _hand_now[k].lerp(_brush_at[k] + Vector3(0.0, 0.02 * sin(_time * 5.0 + k), 0.0), 1.0 - exp(-7.0 * delta))
		var side: float = 1.0 if k == 0 else -1.0
		body.reach_hand(k, _hand_now[k], Vector3(side * 0.5, -0.6, -0.8), w)
		body.aim_hand(k, Vector3(side * 0.75, -0.15, -0.35 + 0.8 * (1.0 - gait.moving)), Vector3(0.0, -1.0, 0.25), w)
		body.splay[k] = 0.7 * w
		body.curl[k] = lerpf(body.curl[k], 0.16, w)

## Along a table or a wall, or up against one, her hands go to it.
func _hands_out(delta: float) -> void:
	var flat: Vector3 = Vector3(_velocity.x, 0.0, _velocity.z)
	var still: bool = _gesture.is_empty() and _lean == null and _warm_hands < 0.05 and _crouch < 0.3 and _habit == &"" and not things.has_hold() and ghost < 0.9
	# Nobody leans a hand on a hot hearth.
	still = still and (near_fire(1.3) == null or warmth < 0.1)
	var free: Array[bool] = [true, true]
	for k: int in 2:
		free[k] = still and _brush[k] <= 0.0 and not (_rail >= 0 and _rail_in > 0.0 and _rail_hand == k)
	hands.update(_figure, flat, _player.going, free, delta)

## Once a door gives, she looks where she is going and not at the knob.
func _door_moves() -> bool:
	return not _gesture.is_empty() and _gesture["kind"] == &"door" and float(_gesture["time"]) > float(_gesture["before"]) and not _player.backing_off()

func _reaching(inverse: Transform3D, delta: float) -> void:
	if _poker != null:
		_poker.visible = false
	if _gesture.is_empty():
		return
	_gesture["time"] += delta
	var t: float = _gesture["time"]
	var before: float = _gesture["before"]
	var hold: float = _gesture["hold"]
	var after: float = _gesture["after"]
	if t > before + hold + after:
		_gesture = {}
		return
	var w: float = smoothstep(0.0, before, t) * (1.0 - smoothstep(before + hold, before + hold + after, t))
	# What she has let go of no longer leads her hand: it comes back to her side from where it was.
	var there: Vector3 = _gesture["let"]["there"] if _gesture.has("let") else inverse * _gesture_point()
	var kind: StringName = _gesture["kind"]
	var k: int = _gesture["hand"]
	# Her chest goes with the arm: that shoulder leads.
	var lead: float = 0.0 if _gesture["both"] else (0.13 if k == 1 else -0.13) * w
	poses.spine(0.03 * w, 0.0, lead)
	# Bend to things that are low down or a step away.
	var shoulder: Vector3 = body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
	var held_on: bool = not (_gesture["thing"] as Dictionary).is_empty()
	var low: float = clampf((shoulder.y - 0.52 - there.y) / 0.75, 0.0, 1.0) * w * (0.35 if held_on else 1.0)
	var far: float = clampf((Vector2(there.x - shoulder.x, there.z - shoulder.z).length() - 0.42) / 0.5, 0.0, 1.0) * w
	if low > 0.01 or far > 0.01:
		body.shift(Vector3(0.0, -0.34 * low, -0.16 * low))
		body.turn(&"pelvis", Quaternion(Vector3.RIGHT, 0.46 * low + 0.12 * far))
		poses.spine(0.55 * low + 0.30 * far, 0.0, (0.34 if k == 1 else -0.34) * far)
		poses.nod(-0.35 * low)
		_feet_down()
	var thing: Dictionary = _gesture["thing"]
	if not thing.is_empty() and is_instance_valid(thing["node"]):
		_take_hold(inverse, k, thing, t, before, hold, after, w)
		return
	for h: int in 2:
		if h != k and not _gesture["both"]:
			continue
		var side: float = 1.0 if h == 0 else -1.0
		var from: Vector3 = body.at(&"upperarm_l" if h == 0 else &"upperarm_r")
		var goal: Vector3 = there
		var way: Vector3 = ((there - from) * Vector3(1.0, 0.25, 1.0)).normalized()
		var fingers: Vector3 = way
		var palm: Vector3 = Vector3(-side, 0.0, 0.0)
		var curl: float = 0.35
		match kind:
			&"door":
				palm = (Vector3(-side * 0.5, -0.9, 0.0))
				curl = 0.95 * smoothstep(before * 0.6, before, t)
			&"switch":
				palm = Vector3(-side * 0.6, -0.6, 0.0)
				curl = 0.5
			&"leaves":
				var stir: float = sin((t - before) * 7.0) * smoothstep(before, before + 0.2, t)
				goal += Vector3(0.10 * stir, 0.03 * cos((t - before) * 9.0), 0.0)
				palm = Vector3(-side * 0.5, -0.7, 0.4)
				curl = 0.18
				body.splay[h] = 0.8
			&"push":
				var shove: float = sin(clampf((t - before) / maxf(hold, 0.01), 0.0, 1.0) * PI * 3.0) * 0.04
				goal += Vector3(side * 0.13, side * 0.05, 0.0) + way * shove
				fingers = Vector3(0.0, 1.0, 0.25)
				palm = way
				curl = 0.22
				body.splay[h] = 0.6
			&"poke":
				var jab: float = sin((t - before) * 8.5) * 0.07 * smoothstep(before, before + 0.15, t) * (1.0 - smoothstep(before + hold - 0.2, before + hold, t))
				goal = from + way * (0.50 + jab) + Vector3.DOWN * 0.18
				palm = Vector3(-side, 0.0, 0.0)
				fingers = way + Vector3.DOWN * 0.35
				curl = 1.25
		# The wrist stops short, so the fingers arrive.
		var wrist: Vector3 = goal - fingers.normalized() * (0.095 if kind != &"push" else 0.0) - (palm.normalized() * 0.03)
		if kind == &"push":
			wrist = goal - way * 0.05 + Vector3.DOWN * 0.06
		if kind == &"poke":
			wrist = goal
		# Hands travel in an arc, up and over.
		wrist += Vector3.UP * 0.05 * sin(PI * clampf(t / before, 0.0, 1.0))
		body.reach_hand(h, wrist, Vector3(side * 0.7, -0.8, -0.35), w)
		body.aim_hand(h, fingers, palm, w)
		body.curl[h] = lerpf(body.curl[h], curl, w)
		if kind == &"poke" and _poker != null and w > 0.5:
			_poker.visible = true
			var turned: Quaternion = body.way(&"hand_l" if h == 0 else &"hand_r")
			body.grip[h] = grips.find(h, &"bar", 0.022, turned.inverse() * (there - body.palm_of(h)).normalized())
			body.grip_in[h] = 1.0
			var grip: Vector3 = body.hand_of(h) + turned * body.grip[h].middle
			var tip: Vector3 = (there - grip).normalized()
			_poker.transform = Transform3D(Basis(Quaternion(Vector3.BACK, tip)), grip)

## Opens her hand on the way to a knob or a pull, closes it there, and turns the knob before the door moves.
func _take_hold(inverse: Transform3D, k: int, thing: Dictionary, t: float, before: float, hold: float, after: float, w: float) -> void:
	var side: float = 1.0 if k == 0 else -1.0
	var kind: StringName = thing["kind"]
	var n: Node3D = thing["node"]
	var turned_in: Basis = inverse.basis * n.global_basis
	var out: Vector3 = (turned_in * (thing["out"] as Vector3)).normalized()
	var along: Vector3 = (turned_in * (thing["along"] as Vector3)).normalized()
	var middle: Vector3 = inverse * Contacts.middle_of(thing)
	if _gesture.has("let"):
		out = _gesture["let"]["out"]
		along = _gesture["let"]["along"]
		middle = _gesture["let"]["middle"]
	var held_at: Dictionary = {"out": out, "along": along, "middle": middle, "there": inverse * _gesture_point()}
	# A pull hangs on whatever side of the lamp it is: she comes at it from where she stands.
	if kind == &"pull" or kind == &"cup":
		out = ((body.at(&"upperarm_l" if k == 0 else &"upperarm_r") - middle) * Vector3(1.0, 0.0, 1.0)).normalized()
	var ways: Array[Vector3] = PersonGrip.way_to(kind, k, out, along)
	var there: float = before - (TURN_KNOB if kind == &"knob" else 0.06)
	var shut: float = smoothstep(there * 0.72, there, t) * (1.0 - smoothstep(before + hold, before + hold + after * 0.35, t))
	var turned: Quaternion = body.hand_turn(k, ways[0], ways[1])
	var grip: PersonGrip.Hold = grips.find(k, kind, thing["size"], Vector3.ZERO if kind == &"knob" else turned.inverse() * along)
	if kind == &"knob":
		var twist: float = 0.62 * smoothstep(there, before, t) * (1.0 - smoothstep(before + 0.15, before + hold, t))
		turned = Quaternion(out, twist * side) * turned
	elif kind == &"pull":
		# One short tug.
		middle.y -= 0.018 * smoothstep(there, before, t) * (1.0 - smoothstep(before, before + 0.14, t))
	# In from the front, a little high, with the hand open.
	var way_in: float = 1.0 - smoothstep(there * 0.45, there * 0.95, t) * (1.0 - smoothstep(before + hold + after * 0.2, before + hold + after, t))
	middle += out * 0.07 * way_in + Vector3.UP * 0.02 * way_in
	var lean: float = _lean_to(k, middle - turned * grip.middle, w)
	if _gesture["kind"] == &"door" and not _gesture.has("let"):
		if t <= before:
			_gesture["leant"] = lean
		elif t > before + hold or lean > float(_gesture.get("leant", 0.0)) + DOOR_LEAN:
			_gesture["let"] = held_at
			_gesture["hold"] = minf(t - before, hold)
			_gesture["after"] = LET_GO
	body.take(k, grip, middle, turned, Vector3(side * 0.6, -0.9, -0.3), w, shut)
	body.curl[k] = lerpf(body.curl[k], 0.16, w * (1.0 - shut))

## Leans from the hips, just far enough that her wrist gets there without her arm being stretched. Says how far that is.
func _lean_to(k: int, wrist: Vector3, w: float) -> float:
	var hips: Vector3 = body.at(&"pelvis")
	var shoulder: Vector3 = body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
	var way: Vector3 = ((wrist - shoulder) * Vector3(1.0, 0.0, 1.0)).normalized()
	if way == Vector3.ZERO or shoulder.distance_to(wrist) < body.arm_length * 0.95:
		return 0.0
	var axis: Vector3 = Vector3.UP.cross(way)
	var lean: float = 0.0
	var nearest: float = INF
	var best: float = 0.0
	while lean < 1.05:
		var back: Vector3 = -way * 0.16 * lean
		var gap: float = (hips + back + (shoulder - hips).rotated(axis, lean)).distance_to(wrist)
		if gap < nearest:
			nearest = gap
			best = lean
		if gap < body.arm_length * 0.95:
			break
		lean += 0.02
	var whole: float = best
	best *= w
	# Her hips go back as her shoulders go forward, and her head stays up.
	body.shift(-way * 0.16 * best + Vector3.DOWN * 0.03 * best)
	body.turn(&"pelvis", Quaternion(axis, best * 0.70))
	body.turn(&"spine1", Quaternion(axis, best * 0.30))
	poses.nod(-0.40 * best)
	_feet_down()
	return whole

## The hips have moved, so the legs must find the ground again: lower, if they no longer reach.
## stand: 1 to have her stand as tall as her feet let her.
func _feet_down(stand: float = 0.0) -> void:
	if stand > 0.0:
		var up: float = INF
		for k: int in 2:
			var hip: Vector3 = body.at(&"thigh_l" if k == 0 else &"thigh_r")
			var flat: float = Vector2(hip.x - gait.ankles[k].x, hip.z - gait.ankles[k].z).length()
			up = minf(up, gait.ankles[k].y + sqrt(maxf(pow(body.leg_length * 0.996, 2.0) - flat * flat, 0.04)) - hip.y)
		# No taller than the lean was worked out for.
		body.shift(Vector3.UP * clampf(minf(up, leans.tall(_lean) - body.at(&"pelvis").y), 0.0, 0.12) * stand)
	var drop: float = 0.0
	for k: int in 2:
		var hip: Vector3 = body.at(&"thigh_l" if k == 0 else &"thigh_r")
		var flat: float = Vector2(hip.x - gait.ankles[k].x, hip.z - gait.ankles[k].z).length()
		drop = maxf(drop, hip.y - gait.ankles[k].y - sqrt(maxf(pow(body.leg_length * 0.997, 2.0) - flat * flat, 0.04)))
	body.shift(Vector3.DOWN * minf(drop, 0.3))
	for k: int in 2:
		body.reach_foot(k, gait.ankles[k], gait.turns[k], 1.0)

# --- Leaning on things ----------------------------------------------------------------

func _stand_free() -> void:
	_base = _at
	_aside = Vector3.ZERO
	_lean = null
	_lean_in = 0.0
	_next_lean = _rng.randf_range(3.0, 5.5)
	gait.placed = []

## Whether her weight is on something, and all of it that is going to be.
func is_leaning() -> bool:
	return _lean != null and not _lean_over and _lean_in >= 1.0

## Left alone beside something to lean on, she steps up to it and does; not every time.
func _find_a_lean(speed: float, delta: float) -> void:
	var free: bool = _idle > 0.4 and _gesture.is_empty() and _crouch < 0.05 and not _player.first_person() and not _player.backing_off()
	if _idle < 0.4:
		_next_lean = _rng.randf_range(3.0, 5.5)
	elif _lean == null and free and _idle > _next_lean:
		_next_lean = _idle + _rng.randf_range(9.0, 18.0)
		if _in_house and _habit == &"" and _warm_hands < 0.05 and soak < 0.25 and gait.stair < 0.01 and _rail_in <= 0.0 and near_fire(2.3) == null and _rng.randf() < 0.75:
			lean_on(_somewhere_to_lean())
	if _lean != null:
		if not free or _idle > _lean_until or soak > 0.3:
			_lean_over = true
			gait.placed = []
		if _lean_over:
			_lean_in = move_toward(_lean_in, 0.0, delta * (1.2 if free else 4.5))
			if _lean_in <= 0.0:
				_lean = null
				_next_lean = _idle + _rng.randf_range(12.0, 26.0)
		else:
			var to: Vector3 = (_lean.spot - _base) * Vector3(1.0, 0.0, 1.0) - _aside
			_aside += to.limit_length(minf(to.length() * 4.0, 0.42) * delta)
			var there: bool = to.length() < 0.02 and absf(wrapf(_lean.yaw - facing, -PI, PI)) < 0.05 and gait.feet[0].step < 0.0 and gait.feet[1].step < 0.0
			if _lean_in > 0.0 or there:
				if _lean_in <= 0.0:
					# Her weight arrives a moment before she has it in hand.
					weight.dip_speed += 0.10
				_lean_in = move_toward(_lean_in, 1.0, delta * 0.85)
			if _idle > _next_cross and _lean_in >= 1.0:
				_next_cross = _idle + _rng.randf_range(7.0, 15.0)
				_lean_crossed = not _lean_crossed
				gait.placed = PersonLean.footing(_lean, _lean_crossed)
	# She drifts back to where you put her as she walks off.
	if speed > 0.1:
		_aside = _aside.move_toward(Vector3.ZERO, (0.35 + speed * 0.45) * delta)

## Starts for a lean. Pass null to have her stand up from one.
func lean_on(plan: PersonLean.Plan) -> void:
	if plan == null:
		_lean_over = true
		return
	_lean = plan
	_lean_in = 0.0
	_lean_over = false
	_lean_crossed = _rng.randf() < 0.5
	_lean_until = _idle + _rng.randf_range(18.0, 45.0)
	_next_cross = _idle + _rng.randf_range(9.0, 16.0)
	gait.placed = PersonLean.footing(plan, _lean_crossed)
	if gait.placed.is_empty():
		gait.stood = 1.0 if plan.side == 0 else -1.0
	_weight_goal = (0.75 if plan.side == 0 else -0.75) if plan.way == PersonLean.Way.SHOULDER or plan.way == PersonLean.Way.ONE else 0.45

## The nearest thing that she could lean on without a walk or much of a turn, or null.
func _somewhere_to_lean() -> PersonLean.Plan:
	var all: Array[PersonLean.Plan] = []
	for i: int in _contacts.rests_near(_at + Vector3.UP * 0.92, 0.95):
		all.append_array(leans.on_edge(_contacts.rests[i], facing, _at.y))
	for j: Dictionary in _contacts.jambs:
		if (j["at"] as Vector3).distance_to(_at) < 0.95:
			var p: PersonLean.Plan = leans.on_jamb(j, facing, _at.y)
			if p != null:
				all.append(p)
	var best: PersonLean.Plan = null
	var least: float = INF
	for p: PersonLean.Plan in all:
		var far: float = Vector2(p.spot.x - _at.x, p.spot.z - _at.z).length()
		var turn: float = absf(wrapf(p.yaw - facing, -PI, PI))
		# Her whole weight on it sooner than a hand.
		var cost: float = far + turn * 0.22 + (0.25 if p.way == PersonLean.Way.ONE else 0.0) + _rng.randf() * 0.12
		if far < LEAN_STEP and turn < LEAN_TURN and cost < least and can_lean(p):
			least = cost
			best = p
	return best

## Whether there is a level floor and room for her where a lean would put her, and nothing in the way of getting there.
func can_lean(p: PersonLean.Plan) -> bool:
	# Not on the stairs. The level floor before and after them will do.
	var climb: float = _contacts.climb_at(p.spot, _at.y)
	if is_finite(climb) and absf(climb - _at.y) > 0.03:
		return false
	# All round where her feet will be: it may be at the top of a stairwell.
	for by: Vector3 in [Vector3.ZERO, Vector3(0.20, 0.0, 0.0), Vector3(-0.20, 0.0, 0.0), Vector3(0.0, 0.0, 0.26 if p.way == PersonLean.Way.BACK else -0.22)]:
		var under: Dictionary = ground_at(Vector3(p.spot.x, _at.y, p.spot.z) + Basis(Vector3.UP, p.yaw + PI) * by)
		if under.is_empty() or absf(float(under["y"]) - _at.y) > 0.03:
			return false
	if p.way != PersonLean.Way.SHOULDER and not _clear_above(p):
		return false
	return _player.can_stand_at(p.spot + Vector3.UP * 0.02, 0.15) and _open(_at, p.spot + (_at - p.spot).limit_length(0.04))

## Whether there is nothing where her chest will be, such as a lantern on the post of a railing.
func _clear_above(p: PersonLean.Plan) -> bool:
	if TouchWorld.current == null:
		return true
	var chest: CapsuleShape3D = CapsuleShape3D.new()
	chest.radius = 0.11
	chest.height = 0.42
	var ask: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	ask.shape = chest
	ask.collision_mask = TouchWorld.LAYER
	ask.exclude = TouchWorld.current.movers()
	ask.transform = Transform3D(Basis.IDENTITY, Vector3(p.spot.x, maxf(p.at.y + 0.04 + chest.height * 0.5, _at.y + 1.02), p.spot.z))
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if not space.intersect_shape(ask, 1).is_empty():
		return false
	if p.way == PersonLean.Way.FOREARMS:
		# Nor on either side where an elbow goes, and as far as it moves while she leans.
		var elbow: BoxShape3D = BoxShape3D.new()
		elbow.size = Vector3(0.13, 0.08, 0.16)
		ask.shape = elbow
		var facing: Basis = Basis(Vector3.UP, atan2(-p.out.x, -p.out.z))
		for side: float in [1.0, -1.0]:
			ask.transform = Transform3D(facing, p.at + facing * Vector3(side * 0.25, 0.095, -0.10))
			if not space.intersect_shape(ask, 1).is_empty():
				return false
	return true

func _leaning(inverse: Transform3D, _delta: float) -> void:
	if _lean == null or _lean_in <= 0.0:
		return
	# Her weight goes down quickly, then she lets the last of it go.
	var w: float = smoothstep(0.0, 1.0, _lean_in)
	var local: Vector3 = inverse * _lean.at
	leans.elbow_out = touch.arms[_lean.side].lies.elbow.x * (1.0 if _lean.side == 0 else -1.0)
	leans.bend(_lean, w, local, 0.05 * sin(_time * 0.31) * sin(_time * 0.13 + 1.0))
	_feet_down(w)
	leans.rest_arms(_lean, smoothstep(0.15, 0.85, _lean_in), local, inverse.basis * _lean.out)

## A hand on the stair rail. It never lifts, but it does not glide either: it holds a place while her weight goes
## past, then slides on to the next, once for each stair or so. Which way the rail runs says all of it, so it holds
## just as well when she stops, turns round or comes down.
func _railing(inverse: Transform3D, delta: float) -> void:
	var rails: Array[Dictionary] = _contacts.rails
	var ahead: Vector3 = Basis(Vector3.UP, facing) * Vector3.FORWARD
	var busy_hand: int = -1 if _gesture.is_empty() else int(_gesture["hand"])
	if _rail < 0 or _rail_in <= 0.0:
		_rail = -1
		var nearest: float = 0.60
		for i: int in rails.size():
			if not rails[i]["sloped"]:
				continue
			var r: Vector4 = _beside_rail(i, ahead)
			# On the stair, or about to be, with the rail at a height for a hand.
			if r.w > 0.55 and r.w < 1.25 and absf(r.y) > 0.10 and absf(r.y) < nearest and r.z > 0.6 and r.x > 0.0 and r.x < _rail_length(i) - 0.10:
				nearest = absf(r.y)
				_rail = i
				_rail_hand = 0 if (inverse.basis * _rail_across(i)).x * r.y > 0.0 else 1
	var held: bool = false
	if _rail >= 0:
		var r: Vector4 = _beside_rail(_rail, ahead)
		var run: float = _rail_length(_rail)
		held = absf(r.y) < 0.70 and absf(r.z) > 0.35 and r.w > 0.40 and r.w < 1.35 and r.x > -0.06 and r.x < run + RAIL_LEAD - 0.04 and _habit == &"" and _lean == null and _crouch < 0.5 and busy_hand != _rail_hand
		var points: PackedVector3Array = rails[_rail]["points"]
		var up: float = signf(points[-1].y - points[0].y)
		var heading: float = signf(ahead.dot(_rail_along(_rail)))
		_rail_heading = lerpf(_rail_heading, heading, 1.0 - exp(-5.0 * delta)) if _rail_in > 0.0 else heading
		var s: float = _rail_way(_rail)
		s += RAIL_LEAD * _rail_heading * (1.0 if heading * up > 0.0 else 0.25) # going down it is beside her: ahead, the rail falls away
		s += RAIL_HOLD / TAU * sin(TAU * s / RAIL_HOLD)
		s = clampf(s, 0.05, run - 0.05)
		_rail_at = points[0].lerp(points[-1], s / run)
	_rail_in = move_toward(_rail_in, 1.0 if held else 0.0, delta * (lerpf(1.3, 2.6, gait.stair) if held else 3.2))
	if _rail < 0 or _rail_in <= 0.0:
		return
	_arms_next = Arms.HANG
	var w: float = smoothstep(0.0, 1.0, _rail_in)
	var k: int = _rail_hand
	var side: float = 1.0 if k == 0 else -1.0
	var out: Vector3 = (inverse.basis * (rails[_rail]["out"] as Vector3)).normalized()
	var along: Vector3 = inverse.basis * ((rails[_rail]["points"] as PackedVector3Array)[-1] - (rails[_rail]["points"] as PackedVector3Array)[0]).normalized()
	var size: float = rails[_rail]["size"]
	var middle: Vector3 = inverse * _rail_at - out * size * 0.5
	var shoulder: Vector3 = body.at(&"upperarm_l" if k == 0 else &"upperarm_r")
	var far: float = clampf((shoulder.distance_to(middle) - 0.44) / 0.20, 0.0, 1.0) * w
	poses.spine(0.14 * far, 0.14 * side * far, -0.16 * side * far)
	var ways: Array[Vector3] = PersonGrip.way_to(&"rail", k, out, along)
	var turned: Quaternion = body.hand_turn(k, ways[0], ways[1])
	var grip: PersonGrip.Hold = grips.find(k, &"rail", size, turned.inverse() * along)
	body.take(k, grip, middle + out * 0.10 * (1.0 - w), turned, Vector3(side * 0.7, -0.45, -0.8), w, smoothstep(0.55, 1.0, _rail_in))

func _rail_along(i: int) -> Vector3:
	var points: PackedVector3Array = _contacts.rails[i]["points"]
	return ((points[-1] - points[0]) * Vector3(1.0, 0.0, 1.0)).normalized()

func _rail_across(i: int) -> Vector3:
	return Vector3.UP.cross(_rail_along(i))

func _rail_length(i: int) -> float:
	var points: PackedVector3Array = _contacts.rails[i]["points"]
	return Vector2(points[-1].x - points[0].x, points[-1].z - points[0].z).length()

## How far along a rail she is, level.
func _rail_way(i: int) -> float:
	return (_at - (_contacts.rails[i]["points"] as PackedVector3Array)[0]).dot(_rail_along(i))

## Where she is by a rail: how far along it the way she is going, how far to the side it is, how well she faces along it, and how high it is there.
func _beside_rail(i: int, ahead: Vector3) -> Vector4:
	var points: PackedVector3Array = _contacts.rails[i]["points"]
	var run: float = _rail_length(i)
	var s: float = _rail_way(i)
	var to: float = ahead.dot(_rail_along(i))
	var high: float = lerpf(points[0].y, points[-1].y, clampf(s / run, 0.0, 1.0)) - _at.y
	return Vector4((s if to > 0.0 else run - s) + RAIL_LEAD, (points[0] - _at).dot(_rail_across(i)), absf(to), high)

# --- In the air, in the water, on the slide --------------------------------------------

func _in_air(delta: float) -> void:
	var flat: Vector3 = Vector3(_velocity.x, 0.0, _velocity.z)
	if flat.length() > 0.8:
		_turn_to(_yaw_of(flat), 6.0, 5.0, delta)
	_fall_rise = lerpf(_fall_rise, _player.velocity.y, 1.0 - exp(-18.0 * delta))
	_figure = _stand_frame()
	_walk_pose(minf(flat.length(), 1.2) * 0.35, 0.0)
	var below: Dictionary = ground_at(_at + Vector3.DOWN * 0.2)
	var landing: float = 0.0
	if not below.is_empty() and _player.velocity.y < 0.0:
		landing = 1.0 - clampf((_at.y - float(below["y"])) / 0.45, 0.0, 1.0)
	poses.spine(0.12 + 0.10 * landing)
	poses.airborne(_fall_rise, landing, _mode_time, smoothstep(0.45, 0.9, _mode_time))
	_carry_over(delta)

func _in_water(delta: float) -> void:
	var v: Vector3 = _velocity
	var speed: float = v.length()
	var flat: Vector3 = Vector3(v.x, 0.0, v.z)
	var below: bool = _player.state_name() == &"Underwater"
	_under = lerpf(_under, 1.0 if below else 0.0, 1.0 - exp(-4.0 * delta))
	var was: float = facing
	if flat.length() > 0.35:
		_turn_to(_yaw_of(flat), 4.5, 3.6, delta)
	else:
		_turn_to(_player.global_rotation.y, 1.6, 1.4, delta)
	_swim_yaw_rate = lerpf(_swim_yaw_rate, wrapf(facing - was, -PI, PI) / maxf(delta, 1e-4), 1.0 - exp(-5.0 * delta))
	_going = lerpf(_going, smoothstep(0.30, 0.95, speed), 1.0 - exp(-3.2 * delta))
	var dive: float = atan2(-v.y, maxf(flat.length(), 0.25)) if below and speed > 0.35 else 0.0
	_tip = lerpf(_tip, 1.36 + clampf(dive, -1.5, 1.4) if below else 1.26, 1.0 - exp(-4.0 * delta))
	_stroke = fposmod(_stroke + delta * lerpf(0.46, 0.66, clampf(speed / 2.6, 0.0, 1.0)) * smoothstep(0.1, 0.5, _going), 1.0)
	_swim_roll = lerpf(_swim_roll, clampf(_swim_yaw_rate * 0.20, -0.45, 0.45), 1.0 - exp(-4.0 * delta))
	_figure = _stand_frame()
	poses.swim(Vector3(0.0, Player.EYE_HEIGHT - 0.03, 0.12), _going, _tip, _stroke, _time * 0.62, _swim_roll, _under)
	_carry_over(delta)

func _on_slide(delta: float) -> void:
	var state: Node = _player.get_node(^"States/SlideRiding")
	var slide: Waterslide = state.get(&"slide")
	if slide == null:
		return
	var progress: float = state.get(&"progress")
	var speed: float = state.get(&"speed")
	var along: Vector3 = slide.direction_at(progress)
	var bank_: float = slide.bank_at(progress)
	var ahead: Vector3 = slide.direction_at(progress + 0.6)
	var bend: float = wrapf(_yaw_of(ahead) - _yaw_of(along), -PI, PI)
	_sway = lerpf(_sway, clampf(-bend * speed * 0.22, -0.8, 0.8), 1.0 - exp(-5.0 * delta))
	_steep = lerpf(_steep, clampf(-along.y * 1.6, 0.0, 1.0), 1.0 - exp(-4.0 * delta))
	var rush: float = clampf((speed - 4.6) / 1.4, 0.0, 1.0) * (1.0 if _mode_time > 1.2 else 0.0)
	_thrill = lerpf(_thrill, rush, 1.0 - exp(-3.0 * delta))
	facing = _yaw_of(along)
	var right: Vector3 = along.cross(Vector3.UP).normalized()
	var up: Vector3 = right.cross(along).normalized().rotated(along, bank_)
	var seat: Vector3 = _at + Vector3.DOWN * 0.12
	_figure = Transform3D(Basis(up.cross(along).normalized(), up, along).orthonormalized(), seat)
	poses.ride(_steep, _thrill, _sway, _time)
	_carry_over(delta)
	# Getting in, she lifts her feet over the rim and then puts them down.
	var over: float = 0.30 * smoothstep(0.0, 0.10, _mode_time) * (1.0 - smoothstep(0.35, 0.85, _mode_time))
	if over > 0.001:
		for k: int in 2:
			body.reach_foot(k, body.ankle_of(k) + Vector3.UP * over, body.way(&"foot_l" if k == 0 else &"foot_r"))

func _climbing(delta: float) -> void:
	var t: float = clampf(_mode_time / CLIMB_TIME, 0.0, 1.0)
	var ahead: Vector3 = Vector3(_climb_to.x - _climb_from.x, 0.0, _climb_to.z - _climb_from.z)
	# Up against the wall first, then over.
	var over: float = smoothstep(0.38, 0.95, t)
	var up: float = smoothstep(0.08, 0.70, t)
	_at = Vector3(_climb_from.x + ahead.x * over, lerpf(_climb_from.y, _climb_to.y, up), _climb_from.z + ahead.z * over)
	_velocity = Vector3.ZERO
	_figure = _stand_frame()
	var inverse: Transform3D = _figure.affine_inverse()
	var fold: float = sin(PI * clampf(t * 1.05, 0.0, 1.0))
	poses.fresh(Vector3(0.0, REST_PELVIS - 0.26 * fold * smoothstep(0.3, 0.6, t), -0.08 * fold), 0.75 * fold)
	poses.spine(0.45 * fold)
	poses.nod(-0.75 * fold)
	var side_way: Vector3 = _figure.basis.x
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		var hold: Vector3 = inverse * (_climb_edge + side_way * side * 0.27 + _figure.basis.z * 0.06 + Vector3.UP * 0.055)
		var w: float = smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.62, 0.80, t))
		body.reach_hand(k, hold, Vector3(side, 0.3, -0.8), w)
		body.aim_hand(k, Vector3(-side * 0.25, 0.0, 1.0), Vector3.DOWN, w)
		body.curl[k] = 0.15
		# One knee comes up and over, then the other leg follows.
		var start: float = 0.40 if k == 1 else 0.60
		var f: float = smoothstep(start, start + 0.28, t)
		var hang: Vector3 = body.at(&"thigh_l" if k == 0 else &"thigh_r") + Vector3(side * 0.03, -0.72 + 0.06 * sin(_time * 7.0 + side), -0.14)
		var place: Vector3 = inverse * _climb_to + PersonGait.STANCE[k] + Vector3(0.0, body.ankle_height, -0.125)
		var foot: Vector3 = hang.lerp(place, f) + Vector3(side * 0.10, 0.30, 0.0) * sin(PI * f)
		body.reach_foot(k, foot, Quaternion(Vector3.RIGHT, 0.7 * (1.0 - f)), 1.0, Vector3(side * 0.45 * sin(PI * f), 0.2, 1.0))
	_carry_over(delta)
	if t >= 1.0:
		mode = Mode.CLIMB
		_at = _climb_to
		_become(Mode.GROUND, 0.25)

# --- Sitting -------------------------------------------------------------------------------

## The Player has chosen a seat. Works out how she will fit it and how to walk round to it.
func take_seat(seat: Seat) -> void:
	_seat = seat
	_seat_yaw = seat.facing_yaw()
	_sit = Sit.COMING
	_sit_t = 0.0
	_seat_habit = 0
	_next_seat_habit = _rng.randf_range(1.0, 2.2) # once down she makes herself comfortable
	_plan = _fit(seat)
	_plan_now = _plan.duplicate(true)
	_path = _way_to(_plan["spot"])
	_over = _path.is_empty() and seat_is_wet(seat.eye_position())
	if _over:
		_path = PackedVector3Array([_plan["spot"]])

## Where to stand when getting up, or null if she has not moved from where she was.
func standing_place() -> Variant:
	if _seat == null or seat_is_wet(_seat.eye_position()):
		return null
	var spot: Vector3 = _at if _sit == Sit.COMING else _plan["spot"]
	# Her calves touch the seat as she gets up; she needs a little more room than that to walk off.
	var way: Vector3 = Basis(Vector3.UP, _seat_yaw) * Vector3.FORWARD
	for out: float in [0.0, 0.07, 0.14, 0.22, 0.32, -0.1, -0.2]:
		if _player.can_stand_at(spot + way * out):
			return spot + way * out
	return spot

## Turns a seat's measured shape into a pose. Lengths run from its eye point: x to her left, z the way it faces.
func _fit(seat: Seat) -> Dictionary:
	var eye: Vector3 = seat.eye_position()
	var way: Vector3 = Basis(Vector3.UP, _seat_yaw) * Vector3.FORWARD
	var left: Vector3 = Vector3.UP.cross(way)
	var s: Dictionary = seats.find(eye) if seats != null else {}
	var heights: PackedFloat32Array = s.get("heights", PackedFloat32Array())
	var top: float = -0.70
	var edge: float = 0.24
	var behind: float = s.get("back_low", 0.30)
	var behind_high: float = s.get("back_high", 0.40)
	var table: bool = false
	if heights.size() > 8:
		# The seat itself is what lies under and just in front of her.
		var under: Array[float] = []
		for i: int in range(4, 10):
			if is_finite(heights[i]):
				under.append(heights[i])
		if not under.is_empty():
			under.sort()
			@warning_ignore("integer_division")
			top = under[under.size() / 2]
		edge = 0.0
		for i: int in range(6, heights.size()):
			if not is_finite(heights[i]) or absf(heights[i] - top) > 0.16:
				for j: int in range(i, mini(i + 4, heights.size())):
					table = table or (is_finite(heights[j]) and heights[j] > top + 0.18)
				break
			edge = SeatShapes.FIRST + i * SeatShapes.STEP
	var long_: bool = edge > 0.70
	var hips: float
	if behind > 0.75:
		hips = edge - 0.27
	else:
		hips = -behind + 0.155
	if not long_:
		hips = clampf(hips, edge - 0.475, edge - 0.17)
	# Lean back until her shoulders find the back of it.
	var gap: float = maxf(hips + behind_high - 0.13, 0.0)
	var lean: float = -clampf(atan2(gap, 0.46), 0.04, 0.62) if behind_high < 0.75 else 0.03
	# A low back only catches her waist: she sinks into it and lets her shoulders go a little beyond.
	if behind_high >= 0.75 and behind < 0.5:
		lean = -0.20
	# Where she stands to sit down and get up: in front if there is room, else beside it.
	var places: Array[Vector2] = [Vector2(0.0, edge + 0.17)]
	if table:
		places = []
	if long_:
		places = [Vector2(0.62, 0.35), Vector2(-0.62, 0.35)]
	else:
		places.append_array([Vector2(0.50, 0.05), Vector2(-0.50, 0.05), Vector2(0.50, -0.22), Vector2(-0.50, -0.22), Vector2(0.0, -0.62), Vector2(0.62, 0.35), Vector2(-0.62, 0.35)])
	var from: Vector2 = places[0]
	var best: float = INF
	var ground: float = eye.y - 1.14
	var wet: bool = seat_is_wet(eye)
	for i: int in places.size():
		var p: Vector2 = places[i]
		var at: Vector3 = eye + left * p.x + way * p.y
		var floor_: Dictionary = _floor_under(at, eye.y + top)
		if i == 0 and not floor_.is_empty():
			ground = floor_["y"]
		if not wet:
			# Not on the next cushion, and with room for her, though her legs may touch the seat.
			if floor_.is_empty() or float(floor_["y"]) > eye.y + top - 0.22 or not _player.can_stand_at(Vector3(at.x, floor_["y"], at.z), 0.11 if i == 0 else 0.17):
				continue
		elif floor_.is_empty():
			continue
		var far: float = Vector2(at.x - _at.x, at.z - _at.z).length() * 0.5 + 0.35 * i * (1.0 if not (table or long_) else 0.25)
		if far < best:
			best = far
			from = p
			ground = floor_["y"]
	var spot: Vector3 = eye + left * from.x + way * from.y
	spot.y = ground
	var base: float = eye.y - spot.y        # figure height of the eye point
	var seat_h: float = base + top
	var origin: Vector3 = Vector3(from.x, 0.0, from.y)
	var aside: bool = absf(from.x) > 0.1 or from.y < 0.0
	var plan: Dictionary = {"spot": spot, "long": long_, "hips": Vector3(0.0, seat_h + 0.090 - (minf(SINKS, float(s.get("deep", 0.1)) * 0.45) if s.get("soft", false) else 0.0), hips) - origin, "lean": lean if lean < 0.0 else -0.05, "slump": 0.18 if lean < 0.0 else 0.27, "curl": 0.36, "aside": aside}
	var hang: bool = seat_h > 0.58
	var ankles: Array = []
	var turns: Array = []
	var knees: Array = []
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		if long_:
			var z: float = hips + 0.80
			var h: float = top
			var i: int = roundi((z - SeatShapes.FIRST) / SeatShapes.STEP)
			if i < heights.size() and is_finite(heights[i]):
				h = heights[i]
			ankles.append(Vector3(side * 0.075, base + h + 0.075, z) - origin)
			turns.append(Quaternion(Vector3.UP, side * 0.22) * Quaternion(Vector3.RIGHT, -1.05))
			knees.append(Vector3(side * 0.12, 1.0, 0.0))
		elif hang:
			ankles.append(Vector3(side * 0.085, seat_h - 0.36, edge + 0.03) - origin)
			turns.append(Quaternion(Vector3.UP, side * 0.12) * Quaternion(Vector3.RIGHT, 0.32))
			knees.append(Vector3(side * 0.08, 0.3, 1.0))
		else:
			ankles.append(Vector3(side * 0.095, body.ankle_height, edge + 0.085 + (0.13 if k == 0 else 0.0)) - origin)
			turns.append(Quaternion(Vector3.UP, side * 0.24))
			knees.append(Vector3(side * 0.20, 0.45, 1.0))
	plan["ankles"] = ankles
	plan["turns"] = turns
	plan["knees"] = knees
	plan["lifts"] = long_ or hang or aside
	plan["still"] = long_ or hang
	plan["arms"] = [s.get("arm_left", Vector3(INF, 0.0, 0.0)), s.get("arm_right", Vector3(INF, 0.0, 0.0))]
	plan["ahead"] = hips
	plan["soft"] = s.get("soft", false)
	plan["deep"] = s.get("deep", 0.1)
	plan["base"] = base
	plan["braced"] = false
	plan["seat"] = seat_h
	_rest_hands(plan, 0)
	return plan

func _floor_under(at: Vector3, seat_y: float) -> Dictionary:
	_query.from = Vector3(at.x, seat_y + 0.22, at.z)
	_query.to = _query.from + Vector3.DOWN * 1.6
	_query.exclude = [_player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_query)
	return {"y": (hit["position"] as Vector3).y} if not hit.is_empty() else {}

func seat_is_wet(eye: Vector3) -> bool:
	return WaterVolume.find_at(get_tree(), eye + Vector3.DOWN * 0.5, 0.0) != null

## Ways to sit. 0: hands where they fall; 1: hands together; 2: leaning forward on her knees; 3: sunk back; 4: warming her hands.
func _rest_hands(plan: Dictionary, manner: int) -> void:
	var hips: Vector3 = plan["hips"]
	var wrists: Array = []
	var fingers: Array = []
	var palms: Array = []
	var armed: Array = [false, false]
	for k: int in 2:
		var side: float = 1.0 if k == 0 else -1.0
		var arm: Vector3 = plan["arms"][k]
		var thigh: Vector3 = Vector3(hips.x + side * 0.115, hips.y + 0.105, hips.z + 0.27)
		var finger: Vector3 = Vector3(-side * 0.55, -0.22, 1.0)
		if manner == 0 and k == 0:
			# One hand lies in her lap, half open.
			thigh = Vector3(hips.x + 0.085, hips.y + 0.100, hips.z + 0.155)
			finger = Vector3(-1.0, -0.12, 0.55)
		var palm: Vector3 = Vector3(-side * 0.1, -1.0, 0.0)
		if manner == 1 or manner == 4:
			thigh = Vector3(hips.x + side * 0.060, hips.y + 0.115 + (0.03 if k == 0 else 0.0), hips.z + 0.17)
			finger = Vector3(-side, -0.1, 0.45)
		elif manner == 2:
			thigh = Vector3(hips.x + side * 0.055, hips.y + 0.17, hips.z + 0.47)
			finger = Vector3(-side * 0.9, -0.35, 0.6)
			palm = Vector3(-side * 0.6, -0.6, -0.2)
		elif is_finite(arm.x) and absf(arm.x) < 0.46:
			thigh = Vector3(hips.x + side * maxf(absf(arm.x), 0.25), (plan["base"] as float) + arm.y + 0.045, hips.z + minf(0.27, arm.z - 0.07 - (plan["ahead"] as float)))
			finger = Vector3(-side * 0.12, -0.18, 1.0)
			armed[k] = true
		wrists.append(thigh)
		fingers.append(finger)
		palms.append(palm)
	plan["wrists"] = wrists
	plan["armed"] = armed
	plan["fingers"] = fingers
	plan["palms"] = palms

func _on_seat(delta: float) -> void:
	if _seat == null:
		return
	match _sit:
		Sit.COMING:
			_walk_over(delta)
			return
		Sit.LOWERING:
			var was: float = _sit_t
			# The seat was measured from the ground at its own foot.
			_at.y = lerpf(_at.y, (_plan["spot"] as Vector3).y, 1.0 - exp(-6.0 * delta))
			_sit_t = minf(_sit_t + delta / LOWER_TIME, 1.0)
			# She lets go for the last of it, and the seat has her.
			if was < LANDS and _sit_t >= LANDS:
				weight.dip_speed += 0.46 if _plan["soft"] else 0.30
			if _sit_t >= 1.0:
				_sit = Sit.SAT
				_idle = 0.0
		Sit.SAT:
			_idle += delta
			_fidget(delta)
		Sit.RISING:
			_sit_t = maxf(_sit_t - delta / RISE_TIME, 0.0)
	_velocity = Vector3.ZERO
	_turn_to(_seat_yaw, 9.0, 5.0, delta)
	_figure = _stand_frame()
	var t: float = smoothstep(0.0, 1.0, _sit_t)
	var sway: Vector2 = Vector2(0.03 * sin(_time * 0.23), 0.05 * sin(_time * 0.17 + 1.0)) * t
	weight.settle(delta)
	poses.sit(t, _plan_now, _sit == Sit.RISING, sway, weight.dip)
	if _warm_hands > 0.0:
		var fire: Node3D = near_fire(3.2)
		if fire != null:
			hold_to_heat(((_figure.affine_inverse() * fire_heart(fire)) * Vector3(1.0, 0.0, 1.0)).normalized(), smoothstep(0.0, 1.0, _warm_hands) * t)
	_warm_hands = move_toward(_warm_hands, 1.0 if _seat_habit == 4 and _sit == Sit.SAT else 0.0, delta * 0.8)
	_carry_over(delta)
	if things.doing != PersonThings.Do.NOTHING:
		_breathe()
		things.update(delta)
	if _sit == Sit.RISING and _sit_t <= 0.0:
		if _after.is_finite():
			climb(_at, _after)
			_after = Vector3.INF
		else:
			_become(Mode.GROUND, 0.30)
			# Up, and a little past it.
			weight.over_speed += Basis(Vector3.UP, facing) * Vector3.FORWARD * 0.34

## Changes how she sits every so often, and eases into it.
func _fidget(delta: float) -> void:
	# She keeps still enough to be looked at: no leaning down to her knees in the middle of it.
	if posing > 0.0:
		_next_seat_habit = maxf(_next_seat_habit, _idle + 4.0)
	if _idle > _next_seat_habit and things.doing == PersonThings.Do.NOTHING:
		_next_seat_habit = _idle + _rng.randf_range(9.0, 22.0)
		var fire: Node3D = near_fire(3.2)
		var choices: Array[int] = [0, 1, 1, 0]
		if not _plan["long"]:
			choices.append(2)
		if fire != null and not _plan["long"]:
			choices.append_array([4, 4, 4])
		var manner: int = choices[_rng.randi() % choices.size()]
		make_comfortable(manner, _rng.randi() % (4 if manner < 2 and not _plan["lifts"] else 3))
	# She gets going gradually, or her head would jolt, and the view with it.
	_settling += delta
	var ease_: float = 1.0 - exp(-3.1 * smoothstep(0.0, 0.9, _settling) * delta)
	for key: StringName in [&"lean", &"slump", &"curl"]:
		_plan_now[String(key)] = lerpf(_plan_now[String(key)], _plan[String(key)], ease_)
	_plan_now["armed"] = _plan["armed"]
	for k: int in 2:
		_plan_now["turns"][k] = (_plan_now["turns"][k] as Quaternion).slerp(_plan["turns"][k], ease_)
	for key: String in ["ankles", "wrists", "fingers", "palms", "knees"]:
		for k: int in 2:
			_plan_now[key][k] = (_plan_now[key][k] as Vector3).lerp(_plan[key][k], ease_)

## Settles into another way of sitting. manner: see _rest_hands. way: what her feet do.
func make_comfortable(manner: int, way: int) -> void:
	# No folding down over her knees with a table in front of her.
	_seat_habit = 0 if manner == 2 and not _room_to_fold() else manner
	# Nor a foot in the air where a table is.
	if way == 3 and not _room_to_cross():
		way = 0
	_settling = 0.0
	_plan = _plan.duplicate(true)
	_rest_hands(_plan, _seat_habit)
	if not _plan.has("lean0"):
		_plan["lean0"] = _plan["lean"]
	_plan["lean"] = 0.62 if _seat_habit == 2 else 0.30 if _seat_habit == 4 else float(_plan["lean0"]) + _rng.randf_range(-0.05, 0.05)
	_plan["slump"] = 0.30 if _seat_habit == 2 else _rng.randf_range(0.14, 0.30)
	if not _plan["still"]:
		# Feet: together, one forward, crossed at the ankle, or one knee over the other.
		var ankles: Array = _plan["ankles"]
		var z: float = (_plan["hips"] as Vector3).z + 0.50
		var x: float = (_plan["hips"] as Vector3).x
		for k: int in 2:
			var side: float = 1.0 if k == 0 else -1.0
			_plan["turns"][k] = Quaternion(Vector3.UP, side * 0.24)
			_plan["knees"][k] = Vector3(side * 0.20, 0.45, 1.0)
			if way == 3:
				# One knee over the other, that foot hanging.
				ankles[k] = Vector3(x, 0.0, 0.0) + (Vector3(-0.150, body.ankle_height + 0.235, z + 0.16) if k == 0 else Vector3(-0.055, body.ankle_height, z + 0.02))
				_plan["knees"][k] = Vector3(-0.42, 1.0, 0.55) if k == 0 else Vector3(-0.05, 0.45, 1.0)
				if k == 0:
					_plan["turns"][k] = Quaternion(Vector3.UP, -0.12) * Quaternion(Vector3.RIGHT, 0.42)
				# Her hands lie on the upper thigh.
				_plan["armed"][k] = false
				_plan["wrists"][k] = Vector3(x + side * 0.035 - 0.02, (_plan["hips"] as Vector3).y + 0.185 + (0.025 if k == 1 else 0.0), (_plan["hips"] as Vector3).z + 0.20)
				_plan["fingers"][k] = Vector3(-side, 0.12, 0.35)
				continue
			ankles[k] = Vector3(x, 0.0, 0.0) + [Vector3(side * 0.095, body.ankle_height, z + 0.02), Vector3(side * 0.10, body.ankle_height, z + (0.16 if k == 0 else -0.05)), Vector3(-side * 0.045, body.ankle_height + (0.05 if k == 0 else 0.0), z + 0.22 + (0.03 if k == 0 else 0.0))][way]
		if way != 3 and not _clear_feet(way == 2) and way != 0:
			make_comfortable(manner, 0)

## Whether nothing is where her chest and forearms go when she leans on her knees.
func _room_to_fold() -> bool:
	if not PersonTouch.on:
		return true
	var hips: Vector3 = _plan["hips"]
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.62, 0.22, 0.42)
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = TouchWorld.HARD
	q.transform = _figure * Transform3D(Basis.IDENTITY, hips + Vector3(0.0, 0.30, 0.42))
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## Whether nothing is where her foot hangs with one knee over the other.
func _room_to_cross() -> bool:
	if not PersonTouch.on:
		return true
	var hips: Vector3 = _plan["hips"]
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = 0.13
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = TouchWorld.HARD
	q.transform = _figure * Transform3D(Basis.IDENTITY, Vector3(hips.x - 0.16, body.ankle_height + 0.20, hips.z + 0.72))
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## Where a table's leg or a footstool is in the way of a foot on the floor, that foot finds a place beside it. Returns
## false if there is none. crossed: at the ankles, and then they have to stay about where they are, or they would not be.
func _clear_feet(crossing: bool = false) -> bool:
	if gait.soles == null or not PersonTouch.on:
		return true
	var found: bool = true
	var yaw: float = _figure.basis.get_euler().y
	var ankles: Array = _plan["ankles"]
	var other: Vector3 = Vector3.INF
	var other_yaw: float = 0.0
	# Ankles crossed, the one underneath is set down first, and the other goes over it.
	for k: int in [1, 0]:
		var turn: Quaternion = _plan["turns"][k]
		var to_ball: Vector3 = body.rest[body.id[StringName("ball_" + PersonBody.SIDES[k])]] - body.rest[body.id[StringName("foot_" + PersonBody.SIDES[k])]]
		var ball: Vector3 = (ankles[k] as Vector3) + turn * to_ball
		var out: float = turn.get_euler().y
		var at: Vector3 = _figure * Vector3(ball.x, 0.0, ball.z)
		var floor_at: Dictionary = ground_at(at)
		if floor_at.is_empty() or float(floor_at["y"]) < at.y - 0.10:
			continue
		# Much higher, that is the top of a table: she has her feet on the floor under it, or in front.
		if float(floor_at["y"]) < at.y + 0.10:
			at.y = floor_at["y"]
		var hip: Vector3 = (_plan["hips"] as Vector3) + Vector3(0.09 if k == 0 else -0.09, 0.0, 0.0)
		var crossed: bool = k == 0 and (ankles[0] as Vector3).x < (ankles[1] as Vector3).x
		# Under a low table there may be no room at all: then further back, nearer to her chair.
		var clear: Array = []
		for back: float in [0.0, 0.12, 0.24]:
			var one: Array = gait.soles.stand(k, at - _figure.basis.z * back, yaw + out, Vector3(_figure.origin.x, at.y, _figure.origin.z), Vector3.INF if crossed else other, other_yaw, _figure * hip, _figure.basis * (_plan["knees"][k] as Vector3))
			if clear.is_empty() or float(one[2]) < float(clear[2]) - 0.2:
				clear = [(one[0] as Vector3) - _figure.basis.z * back, one[1], one[2]]
			if float(clear[2]) < 0.2:
				break
		var by: Vector3 = _figure.basis.inverse() * (clear[0] as Vector3)
		var turned: Quaternion = Quaternion(Vector3.UP, clear[1]) * turn
		var ankle: Vector3 = ball + by - turned * to_ball
		# Down on what is drawn there, the pile of a rug or a stone.
		var up: float = gait.soles.off_ground(_figure, gait.soles.points(k, ankle, turned, 0.0))
		if is_finite(up):
			ankle.y += clampf(up, 0.0 if (ankles[k] as Vector3).y > body.ankle_height + 0.02 else -0.04, 0.06)
		_plan["turns"][k] = turned
		ankles[k] = ankle
		other = at + (clear[0] as Vector3)
		other_yaw = yaw + out + float(clear[1])
		found = found and float(clear[2]) < (0.05 if crossing else 0.3) and not (crossing and by.length() > 0.08)
	return found

## Straight there if the way is clear, else round whichever end of it is.
func _way_to(spot: Vector3) -> PackedVector3Array:
	if _open(_at, spot):
		return PackedVector3Array([spot])
	var way: Vector3 = Basis(Vector3.UP, _seat_yaw) * Vector3.FORWARD
	var side: Vector3 = Vector3.UP.cross(way)
	for out: float in [0.5, 0.9, 1.3]:
		for s: float in [0.0, 0.7, -0.7, 1.2, -1.2]:
			var by: Vector3 = spot + way * out * 0.6 + side * s
			if _open(_at, by) and _open(by, spot):
				return PackedVector3Array([by, spot])
	return PackedVector3Array()

func _open(from: Vector3, to: Vector3) -> bool:
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = 0.15
	shape.height = 1.0
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	q.exclude = [_player.get_rid()]
	q.transform = Transform3D(Basis.IDENTITY, from + Vector3.UP * 0.95)
	q.motion = to - from
	return get_world_3d().direct_space_state.cast_motion(q)[0] > 0.97

func _walk_over(delta: float) -> void:
	var speed: float = 0.0
	var way: Vector3 = Vector3.ZERO
	_sit_t += delta
	if _sit_t > 3.0:
		_path = PackedVector3Array()
	if _path.is_empty():
		# No way round on foot: she is simply there a moment later.
		_at = _at.lerp(_plan["spot"], 1.0 - exp(-7.0 * delta))
	else:
		var to: Vector3 = _path[0] - _at
		var gap: float = Vector2(to.x, to.z).length()
		if gap < 0.05 or (_path.size() > 1 and gap < 0.2):
			if _path.size() > 1:
				_path.remove_at(0)
		way = Vector3(to.x, 0.0, to.z).normalized() if gap > 0.01 else Vector3.ZERO
		speed = minf(clampf(gap * 4.5, 0.0, 1.55 if _path.size() > 1 or gap > 0.5 else 1.0), Vector2(_velocity.x, _velocity.z).length() + 6.0 * delta)
		_at += way * minf(speed * delta, gap)
		var under: Dictionary = ground_at(_at) if _over else {}
		_at.y = lerpf(_at.y, float(under.get("y", (_plan["spot"] as Vector3).y)), 1.0 - exp(-7.0 * delta))
	_velocity = way * speed
	var left: Vector3 = (_plan["spot"] as Vector3) - _at
	var close: bool = Vector2(left.x, left.z).length() < 0.5
	_turn_to(_seat_yaw if close or speed < 0.2 else _yaw_of(way), 9.0, 7.5, delta)
	_figure = _stand_frame()
	_walk_pose(speed, delta)
	_carry_over(delta)
	gait.place_feet(_figure, _velocity, delta)
	_arms(delta)
	var facing_it: bool = absf(wrapf(_seat_yaw - facing, -PI, PI)) < 0.35
	if (Vector2(left.x, left.z).length() < 0.07 and facing_it) or _sit_t > 4.2:
		_sit = Sit.LOWERING
		_sit_t = 0.0
		carry(0.45)

# --- What she looks at, how she feels -------------------------------------------------------

func _moods(delta: float) -> void:
	var speed: float = _velocity.length()
	exertion = move_toward(exertion, clampf((speed - 2.2) / 1.8, 0.0, 1.0) if mode != Mode.SLIDE else 0.3, delta * (0.10 if speed > 2.2 else 0.045))
	_breath += delta * lerpf(1.45, 3.4, exertion)
	var fire: Node3D = near_fire(3.4)
	warmth = move_toward(warmth, 1.0 if fire != null else 0.0, delta * (0.25 if fire != null else 0.10))
	_get_wet(delta)
	_shiver = lerpf(_shiver, smoothstep(0.35, 0.8, soak) * (1.0 - warmth) if mode == Mode.GROUND or mode == Mode.SEAT else 0.0, 1.0 - exp(-1.2 * delta))
	var m: Dictionary[StringName, float] = {}
	if mode == Mode.SLIDE:
		m = {&"smile": 0.5 + 0.5 * _thrill, &"open": 0.55 * _thrill, &"brow_up": 0.5 * _thrill, &"squint": 0.25}
	elif mode == Mode.SWIM:
		var puff: float = smoothstep(0.30, 0.42, _stroke) * (1.0 - smoothstep(0.50, 0.62, _stroke)) * _going
		m = {&"open": 0.35 * puff * (1.0 - _under), &"pucker": 0.5 * _under, &"squint": 0.35 * _under}
	elif mode == Mode.AIR and _mode_time > 0.35:
		m = {&"open": 0.3, &"brow_up": 0.7, &"wide": 0.4}
	elif _habit == &"yawn":
		var y: float = sin(PI * clampf(_habit_at / 3.6, 0.0, 1.0))
		m = {&"open": 0.95 * y, &"brow_in": 0.4 * y, &"shut": 0.9 * smoothstep(0.4, 0.9, y)}
	elif things.is_sipping():
		m = {&"pucker": 0.55 * things.at_lips(), &"part": 0.35 * things.at_lips(), &"smile": 0.35 * smoothstep(3.0, 3.4, things.sip_at)}
	elif _meets_you():
		m = {&"smile": 0.62, &"squint": 0.34, &"brow_up": 0.12}
	elif warmth > 0.4:
		m = {&"smile": 0.38, &"squint": 0.28 * (1.0 - posing)}
	elif _shiver > 0.3:
		m = {&"brow_in": 0.35, &"press": 0.5, &"squint": 0.3}
	elif exertion > 0.4:
		m = {&"part": 0.7, &"open": 0.10}
	elif not _gesture.is_empty():
		m = {&"smile": 0.45 if _gesture["kind"] == &"leaves" else 0.18}
	elif _brush[0] + _brush[1] > 0.6:
		m = {&"smile": 0.42}
	face.mood = m
	face.open_eyes = posing

## In the portrait, now and then, she looks up at whoever is watching.
func _meets_you() -> bool:
	var turn: float = fposmod(_time, 23.0)
	return posing > 0.8 and turn > 19.0 and turn < 21.6

func _get_wet(delta: float) -> void:
	var water: WaterVolume = _player.water
	var line: float = -1.0
	if water != null:
		match mode:
			Mode.SWIM:
				line = 2.0 if _under > 0.5 else 1.52
			Mode.SEAT:
				# Sitting in the tub: up to her ribs.
				line = 1.25 if _figure.origin.y < water.surface_y else -1.0
			_:
				line = water.surface_y - _at.y
	elif mode == Mode.SLIDE and _mode_time > 0.5:
		line = 0.95
	if line > 0.0:
		soak_line = maxf(soak_line, line) if soak > 0.05 else line
		soak = 1.0
	elif soak > 0.0:
		# Three minutes in the open, under one by a fire.
		soak = maxf(soak - delta * (0.0055 + 0.020 * warmth), 0.0)
		if soak <= 0.0:
			soak_line = -1.0
	if _drips != null:
		_drips.emitting = soak > 0.72 and line < 0.0 and ghost < 0.9
		_drips.amount_ratio = clampf((soak - 0.72) / 0.28, 0.05, 1.0)

func _interest(delta: float) -> Vector3:
	var held: Vector3 = things.look(true)
	if held.is_finite():
		return held
	if not _gesture.is_empty() and not _door_moves():
		return _gesture_point()
	if _brush[0] > 0.5 or _brush[1] > 0.5:
		if fposmod(_time, 5.0) < 2.2:
			return _figure * _hand_now[0 if _brush[0] > _brush[1] else 1]
	if posing > 0.15:
		var fire: Node3D = near_fire(3.4)
		if fire != null and not _meets_you() and fposmod(_time, 23.0) < 17.0:
			# Not one spot: her eyes go about in the flames.
			return fire_heart(fire) + Vector3(0.0, -0.10 + 0.14 * sin(floorf(_time * 0.55) * 2.4), 0.16 * sin(floorf(_time * 0.42) * 1.7))
		if _meets_you():
			return _player.camera.global_position
		if fire != null:
			return fire_heart(fire) + Vector3(0.0, -0.45, 0.0)
	if _warm_hands > 0.3:
		var fire: Node3D = near_fire(3.4)
		if fire != null and fposmod(_time, 13.0) < 9.0:
			return fire_heart(fire)
	_glance_left -= delta
	_next_glance -= delta
	if _next_glance <= 0.0:
		_next_glance = _rng.randf_range(2.5, 6.5)
		_glance_left = _rng.randf_range(0.9, 2.8)
		_glance = Vector3.INF
		var head: Vector3 = eyes()
		var near: Array[Vector3] = []
		for n: Node3D in _sights:
			if not is_instance_valid(n) or not n.is_inside_tree():
				continue
			var to: Vector3 = n.global_position - head
			if to.length() < 6.5 and absf(to.y) < 1.8 and absf(wrapf(_yaw_of(to) - facing, -PI, PI)) < 1.35 and to.length() > 0.7:
				near.append(n.global_position)
		if not near.is_empty() and _rng.randf() < 0.65:
			_glance = near[_rng.randi() % near.size()]
		else:
			_glance = head + Basis(Vector3.UP, facing + _rng.randf_range(-0.9, 0.9)) * Vector3(0.0, _rng.randf_range(-1.6, 1.0), -9.0)
	if _glance.is_finite():
		# Something she has walked up to or past is let go.
		var to: Vector3 = _glance - eyes()
		if to.length() < 1.1 or absf(wrapf(_yaw_of(to) - facing, -PI, PI)) > 1.5:
			_glance = Vector3.INF
	if _glance_left > 0.0 and _glance.is_finite() and mode != Mode.SLIDE and mode != Mode.SWIM:
		return _glance
	# Otherwise she looks where you are looking, as far as her neck allows.
	var ahead: Vector3 = Basis(Vector3.UP, facing) * Vector3.FORWARD
	var view: Vector3 = _player.camera_forward()
	if view.dot(ahead) > 0.15:
		ahead = ahead.lerp(view, 0.65 if gait.moving < 0.5 else 0.45)
	return eyes() + ahead.normalized() * 6.0

func _gaze(delta: float) -> void:
	var chest: Quaternion = body.way(&"spine3")
	var target: Vector3 = _figure.affine_inverse() * _interest(delta)
	var from: Vector3 = body.at(&"head") + body.way(&"head") * Vector3(0.0, 0.034, 0.09)
	var way: Vector3 = target - from
	if way.length() < 0.05:
		return
	# Measured from the way the body faces, tipped with the chest only a little: heads stay level.
	var level: Vector3 = way.normalized()
	var want: Vector2 = Vector2(atan2(level.x, level.z), -asin(clampf(level.y, -1.0, 1.0)))
	var chest_way: Vector3 = chest * Vector3.BACK
	var chest_yaw: float = atan2(chest_way.x, chest_way.z)
	var free: float = 1.0
	if mode == Mode.SWIM or mode == Mode.CLIMB:
		free = 1.0 - _going * 0.8 if mode == Mode.SWIM else 0.2
	if _habit != &"":
		free = 1.0 - 0.45 * _habit_in
	want.x = clampf(wrapf(want.x - chest_yaw, -PI, PI), -1.25, 1.25)
	want.y = clampf(want.y, -0.55, 0.85)
	# The head is heavy: it starts late, passes a little beyond and comes back.
	var goal: Vector2 = Vector2(want.x * 0.72, want.y * 0.62) * free
	_look_speed += ((goal - _look) * 58.0 - _look_speed * 13.0) * delta
	_look += _look_speed * delta
	if mode == Mode.SWIM or mode == Mode.SLIDE or mode == Mode.CLIMB:
		poses.nod(_look.y, _look.x, 0.0)
	else:
		# She holds it level, whatever her shoulders do; a trace of the captured movement stays in.
		var level_head: Quaternion = Quaternion(Vector3.UP, chest_yaw + _look.x) * Quaternion(Vector3.RIGHT, _look.y) * Quaternion(Vector3.BACK, -_look.x * 0.08)
		body.aim_head(body.way(&"head").slerp(level_head, 0.84 * free))
	var held: Vector3 = things.look(false)
	if held.is_finite():
		target = _figure.affine_inverse() * held
		from = body.at(&"head") + body.way(&"head") * Vector3(0.0, 0.034, 0.09)
	var after: Vector3 = (body.way(&"head").inverse() * (target - from)).normalized()
	var eyes_to: Vector2 = Vector2(atan2(after.x, after.z), -asin(clampf(after.y, -1.0, 1.0)))
	if absf(eyes_to.x) > 1.2:
		eyes_to = Vector2.ZERO
	face.far = from.distance_to(target)
	# Wide in the dark of the garden, narrower by lamps, narrower still by a fire, and a little wider for whoever she looks at.
	face.light = (0.55 if is_indoors(_at) else 0.12) + 0.35 * minf(_glow, 1.2) - (0.18 if _meets_you() else 0.0)
	var spray: float = 0.55 * _thrill if mode == Mode.SLIDE else 0.0
	if mode == Mode.AIR and _player.feet_water_depth() > 0.0:
		spray = 1.0
	face.update(body, eyes_to, spray, delta)

func _carry_over(delta: float) -> void:
	if _carry_left <= 0.0:
		return
	body.locals_of(_take)
	var root: Vector3 = _figure * body.pos[0]
	# The pelvis turns with the figure, so compare it in the world.
	var turned: Quaternion = _figure.basis.get_rotation_quaternion()
	_take[0] = turned * _take[0]
	if _carry_new:
		_carry_new = false
		if not _last_root.is_finite() or _last_root.distance_to(root) > 1.8:
			_carry_left = 0.0
			return
		for i: int in _take.size():
			_carry[i] = _last[i] * _take[i].inverse()
		_carry_root = _last_root - root
	_carry_left = maxf(_carry_left - delta, 0.0)
	var x: float = _carry_left / _carry_time
	var w: float = x * x * (3.0 - 2.0 * x)
	for i: int in _take.size():
		_take[i] = Quaternion.IDENTITY.slerp(_carry[i] if _carry[i].w >= 0.0 else -_carry[i], w) * _take[i]
	_take[0] = turned.inverse() * _take[0]
	body.compose(_take, _figure.affine_inverse() * (root + _carry_root * w))

## Before her hands are placed, where they are: what she holds must not rise and fall with her shoulders.
func _breathe() -> void:
	_breathed = true
	# Breathing: ribs open and shoulders lift; harder after a run. Shivering is quick and small.
	var air: float = sin(_breath) * lerpf(0.011, 0.034, exertion) * (1.0 - _under)
	body.turn(&"clavicle_l", Quaternion(Vector3.BACK, air * 1.1))
	body.turn(&"clavicle_r", Quaternion(Vector3.BACK, -air * 1.1))
	if _shiver > 0.02:
		var s: float = sin(_time * 61.0) * sin(_time * 7.3) * 0.010 * _shiver
		body.turn(&"spine3", Quaternion(Vector3.UP, s))

func _finish(delta: float) -> void:
	var burning: Fireplace = near_fire(4.5) as Fireplace
	if burning != null:
		_flames = burning.light.global_position + Vector3.DOWN * 0.12
	_glow = move_toward(_glow, burning.blaze if burning != null else 0.0, delta * 1.5)
	_gaze(delta)
	if not _breathed:
		_breathe()
	_breathed = false
	things.after()
	body.locals_of(_last)
	_last[0] = _figure.basis.get_rotation_quaternion() * _last[0]
	_last_root = _figure * body.pos[0]
	global_transform = _figure
	_air = _air.lerp(_wind_here(), 1.0 - exp(-4.0 * delta))
	var wind: Vector3 = _air * 1.6 - _velocity * 0.9
	if mode == Mode.SWIM:
		wind = -_velocity * 5.0
	hair.update(_figure, delta, maxf(_under, 0.55 if mode == Mode.SWIM else 0.0), wind, soak if soak_line > 1.4 else 0.0)
	cloth.update(_figure, delta, _air * 2.2, soak if soak_line > 0.75 else 0.0, _under)
	_press_seat()
	for k: int in 2:
		var f: PersonGait.Foot = gait.feet[k]
		touch.gives[k] = 0.024 if _lean != null and _lean.way == PersonLean.Way.ONE and _lean.side == k else 0.001
		touch.lifted[k] = 1.0 if mode == Mode.SLIDE else sin(PI * clampf(f.step, 0.0, 1.0)) if f.step >= 0.0 else (0.0 if f.planted else 1.0)
	touch.cushioned = _plan.get("soft", false)
	touch.reaching = not _gesture.is_empty()
	# Getting into the slide she lifts them over the rim.
	touch.way_off = 0.32 if mode == Mode.SLIDE else 0.16
	touch.meet(_figure, delta, mode == Mode.GROUND or mode == Mode.SLIDE or (mode == Mode.SEAT and _sit == Sit.COMING), mode == Mode.SEAT and _sit != Sit.COMING, _lean_in if _lean != null else 0.0,
		_lean_in if _lean != null and _lean.way == PersonLean.Way.SHOULDER else 0.0, _hands_busy())
	for k: int in 2:
		# Reaching for something or leaning on it she stands still.
		gait.feet[k].snag = touch.snagged[k] if not touch.reaching and (_lean == null or _lean_in <= 0.0) else Vector3.ZERO
		gait.feet[k].pushed = _figure.basis * (touch.legs[k].end * Vector3(1.0, 0.0, 1.0)) if touch.lifted[k] > 0.0 and gait.feet[k].step < 0.0 else Vector3.ZERO
	body.close_fingers()
	touch.fingers(delta, _hands_busy())
	body.apply()
	touch.press(_meshes, delta)
	var gone: bool = ghost > 0.985
	# Through her own eyes there are no hands to hold it, so it isn't drawn floating there either.
	var held: Thing = things.thing if gone and things.has_hold() else null
	if held != _unseen:
		if is_instance_valid(_unseen):
			_unseen.show()
		if held != null:
			held.hide()
		_unseen = held
	shadow.follow(body, _figure)
	if simple:
		for k: int in 2:
			_shade.follow(k, _figure * body.at(&"ball_l" if k == 0 else &"ball_r") + Vector3.DOWN * 0.045, facing + PI, ground_at, mode in [Mode.GROUND, Mode.AIR, Mode.SEAT] and _under < 0.1 and not gone)
	_shade.visible = simple
	look.measure(eyes(), get_viewport().get_camera_3d())
	for m: MeshInstance3D in _meshes:
		m.visible = not gone and look.shows(m)
		m.set_instance_shader_parameter(&"ghost", ghost)
		m.set_instance_shader_parameter(&"soak", soak)
		m.set_instance_shader_parameter(&"soak_line", soak_line)
	for m: MeshInstance3D in _meshes:
		if m.name == &"Jumper":
			for j: MeshInstance3D in [m, shadow.jumper]:
				j.set_instance_shader_parameter(&"hem", cloth.off[0])
				j.set_instance_shader_parameter(&"sleeve_left", cloth.off[1])
				j.set_instance_shader_parameter(&"sleeve_right", cloth.off[2])
				j.set_instance_shader_parameter(&"ripple", cloth.ripple)
		if m.name == &"Eye" or m.name == &"Tear":
			m.set_instance_shader_parameter(&"fire_at", _flames)
			m.set_instance_shader_parameter(&"fire_glow", _glow)
		if m.name == &"Eye" and look.fine:
			m.set_instance_shader_parameter(&"pupil", face.pupil)
			m.set_instance_shader_parameter(&"lid", face.lid)
		if m.name == &"Skin":
			m.set_instance_shader_parameter(&"flush", clampf(warmth * 0.7 + exertion, 0.0, 1.0))
			m.set_instance_shader_parameter(&"chill", _shiver)

## For each hand, how much it is where it is on purpose: on a rail, a knob or a table top, or round a cup.
func _hands_busy() -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array([body.grip_in[0], body.grip_in[1]])
	if _lean != null and _lean.way in [PersonLean.Way.FOREARMS, PersonLean.Way.HANDS, PersonLean.Way.BACK]:
		out = PackedFloat32Array([maxf(out[0], _lean_in), maxf(out[1], _lean_in)])
	if not _gesture.is_empty():
		for k: int in 2:
			if _gesture["both"] or int(_gesture["hand"]) == k:
				out[k] = 1.0
	return out

## The garden's breeze where she stands. Walls keep it out, all but near an open door.
func _wind_here() -> Vector3:
	if Breeze.current == null or mode == Mode.SWIM:
		return Vector3.ZERO
	var out: Vector2 = Breeze.current.at(_at)
	if not is_indoors(_at):
		return Vector3(out.x, 0.0, out.y)
	var sum: Vector3 = Vector3.ZERO
	for n: Node in get_tree().get_nodes_in_group(&"doors"):
		var d: Door = n as Door
		var far: float = d.global_position.distance_to(_at)
		if d.is_open and far < 4.0:
			var strong: float = Breeze.current.at(d.global_position).length() * exp(-far / 1.6) * 0.8
			sum += ((_at - d.global_position) * Vector3(1.0, 0.0, 1.0)).normalized() * strong
	return sum

## Under a roof with walls round it. The last of the zones is the roof terrace, which is open.
func is_indoors(at: Vector3) -> bool:
	if _zones == null:
		return false
	for i: int in _zones.zones.size() - 1:
		if _zones.zones[i].has_point(at + Vector3.UP * 0.5):
			return true
	return false

## Tells the seat she is on where she presses on it: hips, thighs, the small of her back, her shoulders.
func _press_seat() -> void:
	if mode != Mode.SEAT or _sit == Sit.COMING or _seat == null or Cushions.current == null or not _plan.get("soft", false):
		return
	var from: PackedVector4Array = PackedVector4Array()
	var to: PackedVector4Array = PackedVector4Array()
	for part: Array in _presses():
		var a: Vector3 = _figure * (part[0] as Vector3)
		var b: Vector3 = _figure * (part[1] as Vector3)
		from.append(Vector4(a.x, a.y, a.z, part[2]))
		to.append(Vector4(b.x, b.y, b.z, 0.0))
	Cushions.current.press(_seat.eye_position(), Basis(Vector3.UP, _seat_yaw) * Vector3.FORWARD, from, to, float(_plan["deep"]) * 0.8, _sit == Sit.SAT)

## The parts of her a seat feels, as capsules in figure space: two ends and a radius. Measured from her jeans and jumper.
func _presses() -> Array[Array]:
	var hips: Quaternion = body.way(&"pelvis")
	var chest: Quaternion = body.way(&"spine4")
	var small: Quaternion = body.way(&"spine2")
	var l: Vector3 = body.at(&"thigh_l")
	var r: Vector3 = body.at(&"thigh_r")
	var low: Vector3 = hips * Vector3(0.0, -0.005, -0.012)
	return [
		[l + low, r + low, 0.112],
		[l.lerp(body.knee_of(0), 0.25), l.lerp(body.knee_of(0), 0.95), 0.088],
		[r.lerp(body.knee_of(1), 0.25), r.lerp(body.knee_of(1), 0.95), 0.088],
		[body.at(&"spine2") + small * Vector3(0.055, 0.0, -0.005), body.at(&"spine2") + small * Vector3(-0.055, 0.0, -0.005), 0.092],
		[body.at(&"spine4") + chest * Vector3(0.075, -0.02, 0.0), body.at(&"spine4") + chest * Vector3(-0.075, -0.02, 0.0), 0.092]]

## How far a point is from the nearest part of her head and trunk.
func distance_to_view(from: Vector3) -> float:
	var local: Vector3 = _figure.affine_inverse() * from
	var near: Vector3 = Geometry3D.get_closest_point_to_segment(local, body.at(&"head") + Vector3.UP * 0.05, body.at(&"pelvis"))
	return local.distance_to(near)
