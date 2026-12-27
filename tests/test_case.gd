class_name TestCase
extends Node
## Tiny test base. Methods named test_* run in order; each may await.

var failures: PackedStringArray = PackedStringArray()
var checks: int = 0

func before_each() -> void:
	pass

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame

## Steps physics until the condition holds; returns false on timeout.
func until(condition: Callable, max_frames: int = 600) -> bool:
	for i: int in max_frames:
		if condition.call():
			return true
		await get_tree().physics_frame
	return false

## Gets up from a seat, as a player would: a mug beside it is what E is for.
func get_up() -> void:
	InputRouter.sim_jump = true
	await frames(3)
	InputRouter.sim_jump = false
