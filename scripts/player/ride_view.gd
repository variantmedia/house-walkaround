class_name RideView
extends RefCounted
## Works out beforehand how to watch her come down a slide: from ahead of her and a little to one side, looking back.
## It weighs every way of looking against every place on the slide at once, so the view swings wide before a wall
## instead of being pushed away by it, and never has to hurry. Any slide will do.

## Metres between the places it looks from.
const STEP: float = 0.45
## The ways it may look, off straight back at her.
const OFFS: Array[float] = [-1.5, -1.25, -1.0, -0.75, -0.5, -0.25, 0.0, 0.25, 0.5, 0.75, 1.0, 1.25, 1.5]
## The best is a little off centre.
const BEST: float = 0.45
const BACK: float = 2.8
## How far it looks down on her, the first for choice: over the wall of a tight bend it takes more.
const TIPS: Array[float] = [-0.24, -0.42, -0.60]
## How far beyond the end she still flies.
const BEYOND: float = 2.2

var _yaws: PackedFloat32Array = PackedFloat32Array()
var _tips: PackedFloat32Array = PackedFloat32Array()
## The tops of both walls, left and right by turns, every STEP.
var _rims: PackedVector3Array = PackedVector3Array()
var _camera: PlayerCamera

func _init(slide: Waterslide, camera: PlayerCamera) -> void:
	_camera = camera
	var total: float = slide.length() + BEYOND
	var count: int = ceili(total / STEP) + 1
	var ways: PackedFloat32Array = PackedFloat32Array()
	var costs: Array[PackedFloat32Array] = []
	var from: Array[PackedInt32Array] = []
	var tips: Array[PackedFloat32Array] = []
	var end: Vector3 = slide.direction_at(slide.length())
	for i: int in floori(slide.length() / STEP) + 1:
		_rims.append(slide.rim_at(i * STEP, -1.0))
		_rims.append(slide.rim_at(i * STEP, 1.0))
	for i: int in count:
		var s: float = i * STEP
		var along: Vector3 = slide.direction_at(minf(s, slide.length()))
		var at: Vector3 = slide.rider_position(minf(s, slide.length())) + Vector3.UP * 0.6 + end * Vector3(1.0, 0.0, 1.0) * maxf(s - slide.length(), 0.0)
		var yaw: float = atan2(along.x, along.z)
		ways.append(yaw if i == 0 else ways[i - 1] + wrapf(yaw - ways[i - 1], -PI, PI))
		var cost: PackedFloat32Array = PackedFloat32Array()
		var best: PackedInt32Array = PackedInt32Array()
		var tipped: PackedFloat32Array = PackedFloat32Array()
		tipped.resize(OFFS.size())
		for k: int in OFFS.size():
			var here: float = INF
			for tip: float in TIPS:
				var out: Vector3 = (Basis(Vector3.UP, ways[i] + OFFS[k]) * Basis(Vector3.RIGHT, tip)).z * BACK
				var room: float = camera.clear_way(at, out, PlayerCamera.RADIUS + 0.08)
				var lost: float = 5.0 * (1.0 - room)
				if i * 2 < _rims.size():
					lost += 0.7 * _hidden(at + out, at + Vector3.DOWN * 0.35, i) + 0.35 * _hidden(at + out, at + Vector3.DOWN * 0.4 + along * 0.5, i)
				var price: float = lost + 0.55 * absf(absf(OFFS[k]) - BEST) + 0.9 * (TIPS[0] - tip)
				if price < here:
					here = price
					tipped[k] = tip
				if lost < 0.01:
					break
			if i == 0:
				cost.append(here)
				best.append(0)
				continue
			var least: float = INF
			var by: int = 0
			for j: int in OFFS.size():
				var turn: float = ways[i] + OFFS[k] - ways[i - 1] - OFFS[j]
				var sum: float = costs[i - 1][j] + 2.6 * turn * turn
				if sum < least:
					least = sum
					by = j
			cost.append(here + least)
			best.append(by)
		costs.append(cost)
		from.append(best)
		tips.append(tipped)
	var k: int = 0
	for j: int in OFFS.size():
		if costs[-1][j] < costs[-1][k]:
			k = j
	_yaws.resize(count)
	_tips.resize(count)
	for i: int in range(count - 1, -1, -1):
		_yaws[i] = ways[i] + OFFS[k]
		_tips[i] = tips[i][k]
		k = from[i][k]
	# Rounded off, so that it swings rather than steps.
	for pass_: int in 3:
		_soften(_yaws)
	for pass_: int in 6:
		_soften(_tips)


func yaw_at(progress: float) -> float:
	return _at(_yaws, progress)

func pitch_at(progress: float) -> float:
	return _at(_tips, progress)

func _at(what: PackedFloat32Array, progress: float) -> float:
	var at: float = clampf(progress / STEP, 0.0, what.size() - 1.001)
	return lerpf(what[int(at)], what[int(at) + 1], at - int(at))

func _soften(what: PackedFloat32Array) -> void:
	var was: PackedFloat32Array = what.duplicate()
	for i: int in range(1, what.size() - 1):
		what[i] = (was[i - 1] + was[i] * 2.0 + was[i + 1]) * 0.25

## 1 if a wall of the slide itself stands between two places, near the given one.
func _hidden(eye: Vector3, what: Vector3, near: int) -> float:
	var a: Vector2 = Vector2(eye.x, eye.z)
	var line: Vector2 = Vector2(what.x, what.z) - a
	for i: int in range(maxi(near - 8, 0), near + 8):
		if i * 2 + 3 >= _rims.size():
			break
		for side: int in 2:
			var from: Vector3 = _rims[i * 2 + side]
			var to: Vector3 = _rims[i * 2 + 2 + side]
			var p: Vector2 = Vector2(from.x, from.z)
			var wall: Vector2 = Vector2(to.x, to.z) - p
			var cross: float = line.cross(wall)
			if absf(cross) < 1e-5:
				continue
			var t: float = (p - a).cross(wall) / cross
			var u: float = (p - a).cross(line) / cross
			if t > 0.0 and t < 1.0 and u >= 0.0 and u <= 1.0 and lerpf(eye.y, what.y, t) < lerpf(from.y, to.y, u) and lerpf(eye.y, what.y, t) > lerpf(from.y, to.y, u) - 0.75:
				return 1.0
	return 0.0

func last() -> float:
	return _yaws[-1]

## Which way round leads there from another way of looking with the most room: 1 to the left, -1 to the right.
func way_round(yaw: float, rider: Vector3) -> float:
	var best: float = 1.0
	var top: float = -INF
	for way: float in [1.0, -1.0]:
		var turn: float = wrapf(yaw_at(0.0) - yaw, -PI, PI)
		if turn * way < 0.0:
			turn += TAU * way
		var room: float = -0.35 * absf(turn)
		for i: int in range(1, 9):
			var out: Vector3 = (Basis(Vector3.UP, yaw + turn * i / 9.0) * Basis(Vector3.RIGHT, TIPS[0])).z * 2.35
			room += _camera.clear_way(rider + Vector3.UP * 0.9, out, PlayerCamera.RADIUS)
		if room > top:
			top = room
			best = way
	return best
