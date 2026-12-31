class_name Director
extends RefCounted
## Takes the view in hand whenever she does something by herself: goes down the slide, climbs out of the pool, sits down.
## It turns and tips the same view you turn with the mouse, so nothing is ever cut, walls still count, and when it lets
## go you have the view exactly where it left it.
##
## A nudge of the mouse only leans on it. Look about in earnest and the view is yours until she has finished.

## Looking this far about, in radians, within a second or so, means it.
const MEANT: float = 0.34
## How quickly a nudge is forgotten, a second.
const FORGETS: float = 1.1
## Closer than this to where it is going, a shot that need not hold has arrived.
const THERE: float = 0.02

## One thing to show, and how.
class Shot:
	var name: StringName
	## Which way to look: a yaw, or a Callable that gives one from moment to moment. NAN leaves it alone.
	var yaw: Variant = NAN
	## And how far up or down, in the same way.
	var pitch: Variant = NAN
	## How far back, with the distance setting at 1; 0 is whatever suits what she is doing.
	var back: float = 0.0
	## How far over her shoulder, or INF for as usual.
	var side: float = INF
	## How fast it goes about it, and the most it turns, in radians a second.
	var pace: float = 2.7
	var most: float = 2.2
	## Goes on following until it is let go. Otherwise it is over once it has arrived.
	var holds: bool = false
	## Stays over the water even if she goes under.
	var above: bool = false
	## Which way round to go when it is a long way: 1 to the left, -1 to the right, 0 the shorter.
	var way: float = 0.0
	## Lets go by itself after this long.
	var lasts: float = INF
	var time: float = 0.0

	func _init(called: StringName, yaw_: Variant = NAN, pitch_: Variant = NAN) -> void:
		name = called
		yaw = yaw_
		pitch = pitch_

	func hold() -> Shot:
		holds = true
		return self

	func from(far: float, over: float = INF) -> Shot:
		back = far
		side = over
		return self

	func at_pace(pace_: float, most_: float = 2.2) -> Shot:
		pace = pace_
		most = most_
		return self

	func over_water() -> Shot:
		above = true
		return self

	func round_by(way_: float) -> Shot:
		way = way_
		return self

	func for_only(seconds: float) -> Shot:
		lasts = seconds
		return self

## What is being shown now, or null.
var shot: Shot
## You have looked about in earnest: the view is yours, though it still keeps its distance.
var taken: bool = false
## A recorded walk brings its own view.
var replaying: bool = false

var _player: Player
var _yaw_speed: float = 0.0
var _pitch_speed: float = 0.0
var _tug: Vector2 = Vector2.ZERO
var _urge: float = 0.0
## Still to be turned, kept from jumping over to the other way round.
var _left: float = 0.0
var _fresh: bool = false

func _init(player: Player) -> void:
	_player = player

## Shows something. What it was doing before runs into it without a stop.
func show(next: Shot) -> void:
	if not _allowed():
		return
	# A shot that carries on the last one doesn't ask again for a view you have taken.
	if shot == null:
		taken = false
		_tug = Vector2.ZERO
		_urge = 0.0
	shot = next
	_fresh = true

func is_showing(name: StringName) -> bool:
	return shot != null and shot.name == name

## Lets go. With a name, only if that is what it is showing.
func let_go(name: StringName = &"") -> void:
	if shot != null and (name == &"" or shot.name == name):
		shot = null

func stop() -> void:
	shot = null
	taken = false
	_yaw_speed = 0.0
	_pitch_speed = 0.0

## True while it is turning the view.
func leads() -> bool:
	return shot != null and not taken and not replaying

func above_water() -> bool:
	return shot != null and shot.above

func back(usual: float) -> float:
	return shot.back if shot != null and shot.back > 0.0 else usual

func side(usual: float) -> float:
	return shot.side if shot != null and is_finite(shot.side) else usual

func _allowed() -> bool:
	return Settings.guided_view and not _player.first_person() and _player.person != null

## Something the player did with the mouse or the stick.
func feel(look: Vector2, delta: float) -> void:
	_tug = _tug * exp(-FORGETS * delta) + look
	if shot != null and not replaying and _tug.length() > MEANT:
		taken = true

## Turns the view on. Gives back how far it turned it.
func update(delta: float) -> float:
	if shot != null:
		shot.time += delta
		if shot.time > shot.lasts or not _allowed():
			shot = null
	if replaying or _player.first_person():
		_yaw_speed = 0.0
		_pitch_speed = 0.0
		return 0.0
	if not leads():
		# Whatever way it still had on runs out softly.
		_yaw_speed *= exp(-7.0 * delta)
		_pitch_speed *= exp(-7.0 * delta)
		_urge = 0.0
		return _turn(delta)
	# It gathers way slowly, or the start of it would show.
	# Unless something behind the view presses it up against her: then the sooner it is out of there the better.
	var cramped: float = 1.0 - smoothstep(0.8, 1.6, _player.camera.global_position.distance_to(_player.camera.pivot))
	_urge = minf(_urge + delta * lerpf(1.5, 14.0, cramped), 1.0)
	var pull: float = shot.pace * smoothstep(-0.25, 1.0, _urge) * (1.0 + 1.6 * cramped)
	var goal: float = shot.yaw.call() if shot.yaw is Callable else float(shot.yaw)
	var yaw_left: float = 0.0
	if is_finite(goal):
		yaw_left = wrapf(goal - _player.rotation.y, -PI, PI)
		if _fresh:
			if shot.way != 0.0 and absf(yaw_left) > 0.9 and signf(yaw_left) != signf(shot.way):
				yaw_left += TAU * signf(shot.way)
		else:
			# On the way round, the shorter way may have become the other one.
			yaw_left += TAU * roundf((_left - yaw_left) / TAU)
		_left = yaw_left
		_fresh = false
	_yaw_speed = _toward(_yaw_speed, yaw_left, pull, shot.most * (1.0 + cramped), delta)
	var tip: float = shot.pitch.call() if shot.pitch is Callable else float(shot.pitch)
	var pitch_left: float = tip - _player.pitch if is_finite(tip) else 0.0
	_pitch_speed = _toward(_pitch_speed, pitch_left, pull * 0.8, 0.9, delta)
	var turned: float = _turn(delta)
	_left -= turned
	if not shot.holds and absf(yaw_left) < THERE and absf(pitch_left) < THERE * 2.0 and _urge >= 1.0:
		shot = null
	return turned

## A push that comes to rest exactly there, and never goes faster than it may.
func _toward(speed: float, left: float, pull: float, most: float, delta: float) -> float:
	var want: float = clampf(left * pull * 0.5, -most, most)
	return speed + (want - speed) * (1.0 - exp(-2.0 * pull * delta))

func _turn(delta: float) -> float:
	var by: float = _yaw_speed * delta
	if absf(by) > 1e-6:
		_player.rotate_y(by)
	_player.pitch = clampf(_player.pitch + _pitch_speed * delta, -1.5, 1.5)
	return by
