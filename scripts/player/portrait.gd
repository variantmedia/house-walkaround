class_name Portrait
extends RefCounted
## The one close look at her. Sitting by a fire, with the controls left alone, the view comes round to her face in a
## single move and stays there until anything is touched, then goes back the way it came.
##
## Nothing about it is placed by hand. The angle is found from where the fire is, which way she sits and what stands
## in the way, and how bright the picture is comes from a light meter held to her face.

## Seconds with nothing touched before it begins.
const WAIT: float = 10.0
## A long lens from about a metre: closer than that a wide one would swell her nose.
const LENS: float = 22.0
const REACH: float = 3.2
const RADIUS: float = 0.11
## How far the lamps near her go down, so that the fire is what lights her.
const DIM: float = 0.55
## How many directions are tried, and how many of the places found.
const ROUND: int = 25
const TRIES: int = 40
## How bright her face should be, by the same sum the meter does.
const BRIGHT: float = 0.62

## 0 the usual view, 1 the portrait.
var mix: float = 0.0
## How bright the picture is when this isn't at work: what her eyes are used to (scripts/world/eyes.gd).
var usual_light: float = 1.0
## What the meter last read, for tests and tuning.
var reading: float = 0.0
## Where the view is to stand about her face: round (a yaw), up (a pitch) and how far.
var shot: Vector3 = Vector3.ZERO

var _camera: PlayerCamera
var _player: Player
var _speed: float = 0.0
var _urge: float = 0.0
var _on: bool = false
var _face: Vector3 = Vector3.INF
var _face_speed: Vector3 = Vector3.ZERO
## How far round it goes from the usual view, and which way.
var _turn: float = 0.0
var _held: float = 0.0
var _usual_at: Vector3 = Vector3.INF
var _usual_speed: Vector3 = Vector3.ZERO
## Where the usual view was a frame ago, while it is the one shown.
var _usual_was: Vector3 = Vector3.INF
var _tuck: float = 1.0
var _expose: float = 1.0
var _next_try: float = 0.0
## How far the search for a place has got, and what it has found.
var _looked: int = 0
var _found: Array[Vector3] = []
var _worth: Array[float] = []
var _next_reading: float = 0.0
var _lens: CameraAttributesPractical = CameraAttributesPractical.new()
var _lights: Array[Light3D] = []
## The lamps that are turned down for it, and how bright each was.
var _dimmed: Dictionary[Light3D, float] = {}

func _init(camera: PlayerCamera, player: Player) -> void:
	_camera = camera
	_player = player
	camera.attributes = _lens
	camera.focus = Focus.new(_lens)

func is_on() -> bool:
	return _on

## Takes the usual view and gives back the one to show.
func update(usual: Transform3D, delta: float) -> Transform3D:
	var her: Person = _player.person
	if her == null:
		return usual
	if _on:
		if not _wanted(her):
			_on = false
			_urge = 0.0
	elif mix < 0.001:
		_next_try -= delta
		if _next_try <= 0.0 and InputRouter.quiet > WAIT and _wanted(her):
			_on = _search(her, usual)
			_urge = 0.0
			_held = 0.0
		else:
			_looked = 0
	if not _on and mix <= 0.0:
		_usual_at = Vector3.INF
		_usual_speed = ((usual.origin - _usual_was) / maxf(delta, 1e-4)).limit_length(0.8) if _usual_was.is_finite() else Vector3.ZERO
		_usual_was = usual.origin
		_lens.exposure_multiplier = usual_light
		if her.posing > 0.0:
			her.posing = 0.0
			_lens.exposure_multiplier = usual_light
			_dim(0.0)
			_dimmed.clear()
		return usual
	# In slowly, out promptly, and never with a jerk: the pull itself grows from nothing.
	_urge = minf(_urge + delta * (0.7 if _on else 3.0), 1.0)
	# A long way round takes longer.
	var pull: float = (1.55 if _on else 4.4) * minf(1.0, 2.0 / _length(usual)) * smoothstep(0.0, 1.0, _urge)
	_speed += (pull * pull * ((1.0 if _on else 0.0) - mix) - 2.0 * maxf(pull, 0.4) * _speed) * delta
	# The last of the way back doesn't linger.
	mix = clampf(mix + (_speed - (0.0 if _on else 0.05 * _urge)) * delta, 0.0, 1.0)
	if not _on and mix < 0.0004:
		mix = 0.0
		_speed = 0.0
	her.posing = mix
	_held += delta
	_tick = delta
	# She breathes and moves; the view follows her as a hand-held one would, a little late.
	var face: Vector3 = _middle_of_face(her)
	if not _face.is_finite() or _face.distance_to(face) > 0.6:
		_face = face
		_face_speed = Vector3.ZERO
	_face_speed += ((face - _face) * 13.0 - _face_speed * 7.2) * delta
	_face += _face_speed * delta
	_meter(her, delta)
	# The usual view darts in when something comes before it; from here that would show as a jolt.
	# It may be on the move already, and goes on from there.
	if not _usual_at.is_finite():
		_usual_at = usual.origin
	elif _on:
		_usual_speed += ((usual.origin - _usual_at) * 64.0 - _usual_speed * 16.0) * delta
		_usual_at += _usual_speed * delta
	else:
		# On the way back it has to have caught up by the end.
		_usual_speed = Vector3.ZERO
		_usual_at = _usual_at.lerp(usual.origin, 1.0 - exp(-delta * lerpf(90.0, 10.0, smoothstep(0.0, 0.2, mix))))
	return _between(Transform3D(usual.basis, _usual_at), mix)

## About how many metres the view goes between the two.
func _length(usual: Transform3D) -> float:
	var far: float = usual.origin.distance_to(_face) if _face.is_finite() else 2.0
	return maxf(Vector2(absf(_turn) * (far + shot.z) * 0.5, far - shot.z).length(), 0.5)

## How much of a close-up the picture is, 0 to 1.
func nearness() -> float:
	return _ease(mix)

func fov(usual: float) -> float:
	return lerpf(usual, LENS, _ease(mix))

func _ease(x: float) -> float:
	return smoothstep(0.0, 1.0, x) * 0.5 + x * 0.5

func _wanted(her: Person) -> bool:
	return Settings.portraits and InputRouter.enabled and InputRouter.quiet > 0.25 and _player.state_name() == &"Seated" and her.is_sat() \
		and not _camera.first_person() and Settings.camera_distance >= 0.12 and her.near_fire(REACH) != null

func _middle_of_face(her: Person) -> Vector3:
	return her.eyes() - her.face_way() * 0.035 + Vector3.DOWN * 0.025

## The view part way between the usual one and the portrait: round her, never through her.
func _between(usual: Transform3D, x: float) -> Transform3D:
	var s: float = _ease(x)
	var from: Vector3 = usual.origin - _face
	var yaw: float = atan2(from.x, from.z)
	# The same way round as when it was found, even if the usual view has been swung about since.
	_turn += wrapf(shot.x - yaw - _turn, -PI, PI)
	var drift: float = sin(_held * 0.19) * 0.035 * x
	var near: float = shot.z * (1.0 - 0.07 * smoothstep(3.0, 30.0, _held))
	var off: Vector3 = _on_the_way(from, yaw + _turn * s + drift, shot.y + 0.008 * sin(_held * 0.31) * x, near, s)
	var far: float = off.length()
	var way: Vector3 = off / far
	var at: Vector3 = _face + off
	# Whatever happens, nothing comes between.
	if far > 0.35:
		var free: float = _camera.clear_way(_face + way * 0.30, way * (far - 0.30), RADIUS)
		var hurry: float = 10.0 if free < _free else 1.6
		_free_speed += ((free - _free) * hurry * hurry - _free_speed * 2.0 * hurry) * _tick
		_free = clampf(_free + _free_speed * _tick, 0.0, 1.0)
		at = _face + way * lerpf(far, 0.30 + (far - 0.30) * _free, smoothstep(0.0, 0.3, x))
	var aim: Transform3D = Transform3D(Basis.IDENTITY, at).looking_at(_aim_point(at), Vector3.UP)
	# What the usual view had beyond simply looking at her goes little by little.
	var plain: Transform3D = Transform3D(Basis.IDENTITY, usual.origin).looking_at(_face, Vector3.UP)
	var extra: Quaternion = (plain.basis.inverse() * usual.basis).get_rotation_quaternion()
	return Transform3D(aim.basis * Basis(extra.slerp(Quaternion.IDENTITY, s)), at)

## Where the view stands from her face, part way. It may come in to her before it goes round, to pass inside of something.
func _on_the_way(from: Vector3, round_: float, high: float, near: float, s: float) -> Vector3:
	var up: float = lerpf(atan2(from.y, Vector2(from.x, from.z).length()), high, s)
	var far: float = lerpf(from.length(), near, 1.0 - pow(1.0 - s, _tuck))
	return Vector3(sin(round_) * cos(up), sin(up), cos(round_) * cos(up)) * far

## Her eyes sit above the middle of the picture, with room on the side she looks to.
func _aim_point(at: Vector3) -> Vector3:
	var s: float = _ease(mix)
	var to: Vector3 = (_face - at).normalized()
	var side: Vector3 = to.cross(Vector3.UP).normalized()
	var ahead: float = clampf(_player.person.face_way().dot(side), -0.7, 0.7)
	_room = lerpf(_room, ahead, 0.012)
	return _face + (Vector3.DOWN * 0.012 + side * _room * 0.085) * s

var _room: float = 0.0
var _free: float = 1.0
var _free_speed: float = 0.0
var _tick: float = 0.0

## Looks for a place to stand. Light should come from beyond the far cheek, so that it draws the shape of her face
## and shows in both eyes; the view should be clear; and the room behind her should go back a long way.
## A little of it is done in each frame, about half a second in all, so that nothing stutters. True once it has one.
func _search(her: Person, usual: Transform3D) -> bool:
	_face = _middle_of_face(her)
	if _looked == 0:
		_found.clear()
		_worth.clear()
		_gather()
	elif _looked <= ROUND:
		_weigh(her, usual, _looked - 1)
	elif _looked <= ROUND + TRIES and not _worth.is_empty():
		# The best of them that can be reached without passing through anything.
		var k: int = _worth.find(_worth.max())
		if _worth[k] > -4.0:
			if _reach(_found[k], usual):
				_looked = 0
				return true
			_found.remove_at(k)
			_worth.remove_at(k)
		else:
			_worth.clear()
	else:
		_next_try = 1.0
		_looked = -1
	_looked += 1
	return false

## Marks the places in one direction from her face.
func _weigh(her: Person, usual: Transform3D, i: int) -> void:
	var fire: Vector3 = her.fire_heart(her.near_fire(REACH)) - _face
	var facing: Vector3 = Basis(Vector3.UP, her.facing) * Vector3.FORWARD
	var ahead: float = atan2(facing.x, facing.z)
	var lit: float = wrapf(atan2(fire.x, fire.z) - ahead, -PI, PI)
	# Watching the fire, she turns her head most of the way to it.
	var head: float = clampf(lit, -1.25, 1.25) * 0.72
	var from: Vector3 = usual.origin - _face
	var yaw: float = atan2(from.x, from.z)
	var off: float = head + deg_to_rad(-72.0 + 144.0 / (ROUND - 1) * i)
	for up: float in [0.05, 0.14, -0.04, 0.24]:
		for far: float in [1.08, 0.94]:
			var way: Vector3 = Vector3(sin(ahead + off) * cos(up), sin(up), cos(ahead + off) * cos(up))
			if _camera.clear_way(_face + way * 0.30, way * (far - 0.15), RADIUS) < 1.0:
				continue
			var across: float = absf(wrapf(off - lit, -PI, PI))
			var turned: float = absf(off - head)
			var deep: float = _camera.clear_way(_face - way * 0.35, -way * 4.0, 0.05) * 4.0
			var score: float = -1.6 * pow((across - 0.90) / 0.55, 2.0) - 1.3 * pow((turned - 0.48) / 0.50, 2.0) + 0.30 * deep - 2.2 * absf(up - 0.06) - 0.6 * absf(far - 1.08) * 5.0
			score -= 0.12 * absf(wrapf(ahead + off - yaw, -PI, PI))
			_found.append(Vector3(ahead + off, up, far))
			_worth.append(score)

## Tries the ways there: the short way round, closer in to her if need be, and the long way.
func _reach(place: Vector3, usual: Transform3D) -> bool:
	shot = place
	var from: Vector3 = usual.origin - _face
	var short: float = wrapf(shot.x - atan2(from.x, from.z), -PI, PI)
	for path: Vector2 in [Vector2(short, 1.0), Vector2(short, 2.0), Vector2(short, 3.2), Vector2(short - signf(short) * TAU, 1.0), Vector2(short - signf(short) * TAU, 2.0)]:
		_turn = path.x
		_tuck = path.y
		if absf(_turn) < 4.6 and _can_reach(usual):
			_room = 0.0
			_free = 1.0
			_free_speed = 0.0
			_next_reading = 0.0
			_expose = -1.0
			return true
	return false

func _can_reach(usual: Transform3D) -> bool:
	var was: Vector3 = usual.origin
	var from: Vector3 = usual.origin - _face
	for i: int in range(1, 25):
		var s: float = _ease(i / 24.0)
		var at: Vector3 = _face + _on_the_way(from, atan2(from.x, from.z) + _turn * s, shot.y, shot.z, s)
		# Room for it to pass, and her in sight all the way.
		# The usual view may be grazing something, over which it has risen.
		if _camera.clear_way(was, at - was, minf(RADIUS, PlayerCamera.LENS + 0.01 * i)) < 1.0 or _camera.clear_way(at, (_face - at) * 0.72, 0.04) < 1.0:
			return false
		was = at
	return true

## Notes every light in the place, once, and which lamps shine on her now.
func _gather() -> void:
	if _lights.is_empty():
		for n: Node in _player.get_tree().root.find_children("*", "Light3D", true, false):
			_lights.append(n as Light3D)
	_dimmed.clear()
	for n: Light3D in _lights:
		if not is_instance_valid(n):
			continue
		if n is OmniLight3D and not n.get_parent() is Fireplace and (n as Node3D).is_visible_in_tree() and (n as OmniLight3D).global_position.distance_to(_face) < (n as OmniLight3D).omni_range:
			_dimmed[n] = n.light_energy

func _dim(by: float) -> void:
	for l: Light3D in _dimmed:
		if is_instance_valid(l):
			l.light_energy = _dimmed[l] * (1.0 - by)

## Reads the light that falls on her face, and lets the picture settle to suit it, as a photographer would.
## The flicker of the fire is left alone: only the slow change is followed.
func _meter(her: Person, delta: float) -> void:
	_next_reading -= delta
	if _next_reading <= 0.0:
		_next_reading = 0.25
		reading = read_light(her)
	var want: float = clampf(pow(BRIGHT / maxf(reading, 0.02), 0.80), 0.45, 1.7)
	_expose = want if _expose < 0.0 else lerpf(_expose, want, 1.0 - exp(-0.7 * delta))
	var s: float = _ease(mix)
	_dim(DIM * s)
	_lens.exposure_multiplier = lerpf(usual_light, _expose, s)

## How much light reaches her face: the brightest side of it counts most.
func read_light(her: Person) -> float:
	if _lights.is_empty():
		_gather()
	var ahead: Vector3 = her.face_way()
	var ways: Array[Vector3] = [ahead, ahead.rotated(Vector3.UP, 0.9), ahead.rotated(Vector3.UP, -0.9)]
	var sum: Array[float] = [0.0, 0.0, 0.0]
	var at: Vector3 = _middle_of_face(her)
	var space: PhysicsDirectSpaceState3D = her.get_world_3d().direct_space_state
	for l: Light3D in _lights:
		if not is_instance_valid(l) or not l.is_visible_in_tree() or l.light_energy <= 0.0:
			continue
		var to: Vector3 = l.global_basis.z * 30.0 if l is DirectionalLight3D else l.global_position - at
		var strong: float = l.light_energy * l.light_color.srgb_to_linear().get_luminance()
		if l is OmniLight3D or l is SpotLight3D:
			var reach: float = (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range
			var far: float = to.length()
			if far >= reach:
				continue
			if l is SpotLight3D and rad_to_deg((-to).angle_to(-l.global_basis.z)) > (l as SpotLight3D).spot_angle:
				continue
			var fall: float = maxf(1.0 - pow(far / reach, 4.0), 0.0)
			strong *= fall * fall * pow(maxf(far, 0.05), -((l as OmniLight3D).omni_attenuation if l is OmniLight3D else (l as SpotLight3D).spot_attenuation))
		if strong < 0.004:
			continue
		# Lights without shadows shine through walls in the picture too, so only the others are looked for.
		if l.shadow_enabled:
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + to.normalized() * 0.3, at + to * (0.62 if not l is DirectionalLight3D else 1.0), 1)
			if not space.intersect_ray(q).is_empty():
				continue
		for i: int in 3:
			sum[i] += strong * maxf((ways[i].dot(to.normalized()) + 0.15) / 1.15, 0.0)
	return maxf(sum[0], maxf(sum[1], sum[2])) * 0.7 + (sum[0] + sum[1] + sum[2]) * 0.1 + 0.02
