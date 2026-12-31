class_name Climbing
extends PlayerState
## On a ladder. She goes all the way by herself. The stick hurries her or turns her round, and a jump lets go.

## How much faster than her own pace she goes when you push on, and when you run.
const PUSHED: float = 1.30
const RUN: float = 1.75
## She only lets go once she is really on it, and not while she steps over the top.
const HOLD_ON: float = 0.7

var ladder: Ladder
var _began: bool = false
## The stick was already held when she took hold: that was to get here, and says nothing until it is let go.
var _held: bool = false
var _pace: float = 1.0

func begin(target: Ladder) -> void:
	ladder = target

func enter(_previous: StringName) -> void:
	_began = false
	_held = InputRouter.move_vector().length() > 0.3
	_pace = 1.0
	player.velocity = Vector3.ZERO
	player.set_solid(false)
	player.head_height_target = Player.EYE_HEIGHT
	player.person.take_ladder(ladder.climbing_frame(), ladder.shape(), ladder.from_top(player.global_position))
	_show(ladder.from_top(player.global_position))

## What a foot of hers has just come down on.
func underfoot(where: Vector3) -> StringName:
	var high: float = where.y - ladder.global_position.y
	return &"iron" if high > 0.15 and high < ladder.height() - 0.15 else player.surface_below(where)

func exit(_next: StringName) -> void:
	player.set_solid(true)
	player.reset_physics_interpolation()
	player.camera.director.let_go(&"ladder")

func physics_update(delta: float) -> void:
	var her: Person = player.person
	if her.acting() != &"ladder":
		_arrived()
		return
	player.global_position = her.position_now()
	player.velocity = Vector3.ZERO
	var act: PersonActs.Act = her.act_now()
	if act == null:
		return
	if player.first_person() and act.time < 1.2:
		player.rotation.y = lerp_angle(player.rotation.y, her.facing, 1.0 - exp(-4.0 * delta))
	var stick: float = InputRouter.move_vector().y
	if _held:
		_held = InputRouter.move_vector().length() > 0.3
		stick = 0.0
	# Slowing to nothing before she turns back, so that no limb stops dead.
	var turns: bool = absf(stick) > 0.4 and (stick < 0.0) != act.backwards and _between(act)
	var goal: float = 0.0 if turns else RUN if InputRouter.run_held() and not _held else PUSHED if absf(stick) > 0.4 else 1.0
	_pace = move_toward(_pace, goal, delta * 5.0)
	if turns and _pace < 0.05:
		turn_round()
	act.rate = _pace if _between(act) else minf(_pace, 1.25)
	# Down at her feet when she goes down, past her side.
	var looks: float = smoothstep(0.0, 1.0, act.time) * (1.0 - smoothstep(act.length - 0.9, act.length - 0.2, act.time)) if act.backwards else 0.0
	act.glance = act.glance.lerp(Vector3(0.62, 0.42, 0.0) * looks, 1.0 - exp(-4.0 * delta))
	if InputRouter.jump_just_pressed() and _between(act):
		_let_go()

## Away from both ends, where she can turn back or let go.
func _between(act: PersonActs.Act) -> bool:
	return act.now() > HOLD_ON and act.now() < act.length - PersonLadder.OVER

func turn_round() -> void:
	var act: PersonActs.Act = player.person.act_now()
	if act == null or not _between(act):
		return
	act.turn_back()
	_show(act.backwards)

func _arrived() -> void:
	player.velocity = Vector3.ZERO
	player.global_position = player.person.position_now() + Vector3.UP * 0.01
	player.change_state(&"Walking")

func _let_go() -> void:
	var out: Vector3 = -ladder.climbing_frame().basis.z
	player.global_position = player.person.position_now() + out * 0.10
	player.velocity = out * 1.5 + Vector3.UP * 0.9
	player.change_state(&"Falling")

func prompt() -> String:
	var act: PersonActs.Act = player.person.act_now()
	if act == null or not _between(act):
		return ""
	return "Climb up" if act.backwards else "Climb down"

## From behind and to the side, where you see each hand and foot find its rung and how far there is to go. Over the top it
## comes round behind her, and to the ground it is nearly level with her.
func _show(down: bool) -> void:
	var frame: Transform3D = ladder.climbing_frame()
	var on: float = atan2(-frame.basis.z.x, -frame.basis.z.z)
	var middle: Vector3 = frame * Vector3(0.0, ladder.height() * 0.5, -0.45)
	var sides: Array[float] = [0.95, -0.95, 1.2, -1.2, 0.7, -0.7]
	var yaw: float = player.camera.clear_yaw(middle, on, sides, 2.9, -0.10, player.rotation.y)
	var off: float = wrapf(yaw - on, -PI, PI)
	var shot: Director.Shot = Director.Shot.new(&"ladder", func() -> float:
		var act: PersonActs.Act = player.person.act_now()
		var over: float = smoothstep(act.length - PersonLadder.OVER, act.length - 0.3, act.now()) if act != null and not act.backwards else 0.0
		return on + lerpf(off, signf(off) * 0.30, over), func() -> float:
		var act: PersonActs.Act = player.person.act_now()
		if act == null:
			return -0.30 if down else -0.05
		var u: float = act.now() / act.length
		return lerpf(-0.12, -0.34, smoothstep(0.1, 0.8, u)) if act.backwards else lerpf(0.10, -0.16, smoothstep(0.35, 1.0, u)))
	player.camera.director.show(shot.hold().from(2.9, 0.0).at_pace(2.4, 1.8))
