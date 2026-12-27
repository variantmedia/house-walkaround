class_name PersonWeight
extends RefCounted
## What her body does on its own when her feet change their mind. Her trunk rides on her legs as on a soft spring:
## it is driven only by how she really moves, so a hard stop throws her forward and she catches it, a gentle one
## hardly shows, and nothing here knows the names of the things she does.

## How quickly she gathers herself, and how much of the swing each pass takes out of it.
const PULL: float = 8.0
const CATCH: float = 0.42
## Hips against the pull of a stop, and of setting off, which she sees coming.
const STOP: float = 0.42
const START: float = 0.14
const MOST: float = 0.055
const TWIST_PULL: float = 9.5
const TWIST_CATCH: float = 0.38
const TWIST: float = 0.36
const MOST_TWIST: float = 0.20
const DIP_PULL: float = 13.0
const DIP_CATCH: float = 0.38

## How far her hips are past her feet, level, in the world, and how fast they are going there.
var over: Vector3 = Vector3.ZERO
var over_speed: Vector3 = Vector3.ZERO
## How far her shoulders have swung round past the rest of her.
var twist: float = 0.0
var twist_speed: float = 0.0
## How far down she has sunk.
var dip: float = 0.0
var dip_speed: float = 0.0

func still() -> void:
	over = Vector3.ZERO
	over_speed = Vector3.ZERO
	twist = 0.0
	twist_speed = 0.0
	dip = 0.0
	dip_speed = 0.0

## now and was: how she moves over the ground; spin and spun: how fast she turns.
func step(now: Vector3, was: Vector3, spin: float, spun: float, delta: float) -> void:
	var change: Vector3 = (now - was) * Vector3(1.0, 0.0, 1.0)
	var starting: bool = change.dot(now + was) > 0.0
	over_speed -= change * (START if starting else STOP)
	# A stop bends her knees as well.
	if not starting:
		dip_speed += minf(change.length() * 0.10, 0.10)
	# Only the end of a turn: at the beginning her shoulders go first.
	if absf(spin) < absf(spun):
		twist_speed -= (spin - spun) * TWIST
	settle(delta)

## Lets it all swing back to rest.
func settle(delta: float) -> void:
	over_speed += (-over * PULL * PULL - over_speed * 2.0 * CATCH * PULL) * delta
	over = (over + over_speed * delta).limit_length(MOST * 1.6)
	twist_speed += (-twist * TWIST_PULL * TWIST_PULL - twist_speed * 2.0 * TWIST_CATCH * TWIST_PULL) * delta
	twist = clampf(twist + twist_speed * delta, -MOST_TWIST * 1.6, MOST_TWIST * 1.6)
	dip_speed += (-dip * DIP_PULL * DIP_PULL - dip_speed * 2.0 * DIP_CATCH * DIP_PULL) * delta
	dip += dip_speed * delta

## Past a point her muscles stop it going further.
func hips() -> Vector3:
	var far: float = over.length()
	return over / far * MOST * tanh(far / MOST) if far > 1e-4 else Vector3.ZERO

func shoulders() -> float:
	return MOST_TWIST * tanh(twist / MOST_TWIST)
