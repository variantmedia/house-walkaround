extends TestCase
## Whether her hands lie on her and on each other, and do not go in (person_self.gd). Everything is measured against her as
## she is drawn (self_look.gd). Flesh and wool give a little, so what counts is what anyone would see: more than 2.5 cm.

const DEEP: float = 0.025

var place: Node3D
var p: Player
var her: Person
var me: SelfLook

func before_each() -> void:
	InputRouter.clear_simulation()
	if place == null:
		place = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		get_tree().root.add_child.call_deferred(place)
		await frames(4)
		p = place.get_node(^"Player") as Player
		her = p.person
		me = SelfLook.new(her)
	her.hands.always = false
	her.set(&"_next_habit", INF)
	her.set(&"_next_shift", INF)

func _exit_tree() -> void:
	if me != null:
		me.let_go()

## The deepest that any of her arms is in the rest of her now, in words if it is too deep.
func _too_deep() -> String:
	var worst: SelfLook.Found = null
	for f: SelfLook.Found in me.see():
		if worst == null or f.deep > worst.deep:
			worst = f
	return "her %s is %.1f cm in her %s" % [worst.part, worst.deep * 100.0, worst.into] if worst.deep > DEEP else ""

## Arms folded, hands on her hips, and hugging herself when she is cold: they used to be up to 13 cm in her jumper.
func test_her_arms_go_round_her() -> void:
	for habit: StringName in [&"folded", &"hips", &"cold", &"cold2"]:
		p.teleport(Vector3(7.5, 3.05, -4.0), 0.0)
		await frames(40)
		her.set(&"_habit", habit)
		her.set(&"_habit_at", 0.0)
		her.set(&"_idle", 6.0)
		var long: float = her.bank.seconds(habit)
		var bad: PackedStringArray = PackedStringArray()
		for i: int in 8:
			await frames(roundi(long * 60.0 / 8.0))
			var what: String = _too_deep()
			if what != "":
				bad.append(what)
		check(bad.size() < 2, "%s: %s" % [habit, "; ".join(bad)])

func test_her_hands_lie_in_her_lap_1() -> void:
	await _seated(^"Cottage/Seat4")

func test_her_hands_lie_in_her_lap_2() -> void:
	await _seated(^"Cottage/Seat10")

func test_her_hands_lie_in_her_lap_3() -> void:
	await _seated(^"Annex/Seat9")

## However she lays her hands down when she sits, they come to lie on her or on each other, and there they stay.
func _seated(path: NodePath) -> void:
	var seat: Seat = place.get_node(path) as Seat
	p.teleport(seat.eye_position() + Basis(Vector3.UP, seat.facing_yaw()) * Vector3(0.0, -1.0, -0.8), seat.facing_yaw())
	await frames(6)
	p.sit(seat)
	check(await until(func() -> bool: return her.is_sat(), 500), "she never sat down at %s" % path)
	her.set(&"_next_seat_habit", INF)
	for manner: int in 3:
		her.make_comfortable(manner, manner)
		await frames(150)
		var what: String = _too_deep()
		check(what == "", "at %s, hands %d: %s" % [path, manner, what])
		var far: float = 0.0
		var was: PackedVector3Array = [her.body.hand_of(0), her.body.hand_of(1)]
		for i: int in 60:
			await frames(1)
			for k: int in 2:
				far += her.body.hand_of(k).distance_to(was[k])
				was[k] = her.body.hand_of(k)
		check(far / 120.0 < 0.001, "at %s, hands %d: they never lie still, %.1f mm a frame" % [path, manner, far / 120.0 * 1000.0])
	p.change_state(&"Walking")
	await frames(6)
