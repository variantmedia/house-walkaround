class_name Breeze
extends Node
## The one wind that blows through the whole garden. It is a gust pattern that
## travels: what bends the roses by the path reaches the campfire a few seconds
## later, so flames, leaves and falling petals all agree.

const RATE: float = 10.0      # samples a second
const REACH: float = 9.0      # seconds of wind known ahead of and behind the present
const COUNT: int = 180
const PACE: float = 5.5       # metres a second at which gusts cross the garden
const BEARING: float = 2.6

static var current: Breeze

## Where the present is measured: the campfire.
@export var origin: Vector3 = Vector3.ZERO

var way: Vector2 = Vector2.from_angle(BEARING)
## Oldest first; the present is in the middle.
var samples: PackedVector2Array = PackedVector2Array()
## Seconds since the newest sample was due.
var phase: float = 0.0

var _noise: FastNoiseLite = FastNoiseLite.new()
var _time: float = 10.0
var _smooth: Vector2 = Vector2.ZERO

func _enter_tree() -> void:
	current = self
	_noise.frequency = 1.0
	for i: int in COUNT + 60:
		_sample(_time - 6.0 - REACH + i / RATE)

func _exit_tree() -> void:
	if current == self:
		current = null

func _process(delta: float) -> void:
	_time += delta
	phase += delta * RATE
	while phase >= 1.0:
		phase -= 1.0
		_sample(_time + REACH - phase / RATE)

## How gusty it is by the campfire, about -1 to 1. Also feeds its draught.
func gust(time: float) -> float:
	return _noise.get_noise_1d(time * 0.23) + 0.5 * _noise.get_noise_1d(time * 0.9 + 80.0)

func gust_now() -> float:
	return gust(_time)

## The breeze comes up the valley, swings about, and sometimes drops to nothing.
static func strength(gustiness: float, extra: float = 0.0) -> float:
	return clampf(0.42 + 0.75 * gustiness + extra, 0.02, 1.35)

func _sample(time: float) -> void:
	var bearing: float = BEARING + 1.5 * _noise.get_noise_1d(time * 0.11 + 500.0)
	_smooth = _smooth.lerp(Vector2.from_angle(bearing) * strength(gust(time)), 1.0 - exp(-1.6 / RATE))
	if samples.size() >= COUNT:
		samples.remove_at(0)
	samples.append(_smooth)

## Wind in m/s somewhere in the garden, before any shelter.
func at(place: Vector3) -> Vector2:
	var late: float = Vector2(place.x - origin.x, place.z - origin.z).dot(way) / PACE
	var i: float = clampf(COUNT * 0.5 - late * RATE + phase, 0.0, COUNT - 1.001)
	return samples[int(i)].lerp(samples[int(i) + 1], fmod(i, 1.0))
