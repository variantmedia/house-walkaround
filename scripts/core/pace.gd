class_name Pace
extends Node
## Keeps the picture moving evenly, for presets with "hold" on (Balanced).
##
## A share of the window's size says little about how much there is to draw: full screen on a Retina MacBook has four to
## five times the dots of the window the game was tuned in. So it starts from a number of dots, whatever the window, and
## the smoothing (MetalFX on a Mac) fills in the rest. If pictures still come late because the graphics chip can't keep
## up, it draws a little softer; if there is plenty to spare for a while, a little sharper again. It moves seldom and in
## small steps, because each change makes the renderer start its buffers afresh. "Render scale" is the sharpest it goes.

## Dots to start from, and the fewest worth drawing: about what the 1600x900 window has.
const DOTS: float = 1920.0 * 1080.0
const LEAST_DOTS: float = 1.0e6
## It is never softer than the first of these, and in a small window never than the second.
const SOFTEST: Vector2 = Vector2(0.40, 0.60)
## Pictures a second, unless the frame limit says fewer.
const RATE: int = 60
## A picture that took this many times its share is late, and this share of late ones is too many.
const LATE: float = 1.4
const TOO_MANY: float = 0.10
## Seconds that are judged together, that are left alone at the start and after a change, and of ease before it sharpens.
const JUDGES: float = 2.0
const STARTS: float = 5.0
const SETTLES: float = 0.7
const EASE: float = 20.0
## The share of a picture's time the graphics chip has to be busy to be what holds things up, and to have room to spare.
const BUSY: float = 0.60
const IDLE: float = 0.50
## What a change aims for, as a share of that time.
const AIMS: float = 0.80
const STEP: float = 0.90

var scale: float = 1.0

var _frames: PackedFloat32Array = PackedFloat32Array()
var _chip: PackedFloat32Array = PackedFloat32Array()
var _time: float = 0.0
var _wait: float = STARTS
var _easy: float = 0.0
## As sharp as it may get: lowered when sharper turned out to be too much.
var _most: float = 1.0
var _raised: bool = false
var _last: int = 0
var _for: Array = []

func _ready() -> void:
	Settings.changed.connect(_begin)
	get_viewport().size_changed.connect(_begin)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_begin()

func _exit_tree() -> void:
	Settings.scale_limit = 1.0

static func holds() -> bool:
	return bool(Settings.graphics.get("hold", false)) and RenderingServer.get_current_rendering_method() == "forward_plus"

## The scale to start from in a window of this many dots.
static func opening(size: Vector2, sharpest: float) -> float:
	return clampf(sqrt(DOTS / maxf(size.x * size.y, 1.0)), minf(least(size), sharpest), sharpest)

static func least(size: Vector2) -> float:
	return clampf(sqrt(LEAST_DOTS / maxf(size.x * size.y, 1.0)), SOFTEST.x, SOFTEST.y)

func _begin() -> void:
	var size: Vector2 = Vector2(get_window().size)
	var now: Array = [holds(), size, Settings.graphics["render_scale"]]
	# Turning the sound down changes the settings too, and is no reason to start again.
	if now == _for:
		return
	_for = now
	if not now[0]:
		Settings.scale_limit = 1.0
		Settings.apply_scale()
		return
	_most = now[2]
	_raised = false
	_set_scale(opening(size, _most))
	_wait = maxf(_wait, SETTLES)

func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var took: float = (now - _last) / 1.0e6
	_last = now
	if holds():
		feed(took, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()) / 1000.0)

func share() -> float:
	return 1.0 / (mini(Settings.fps_cap, RATE) if Settings.fps_cap > 0 else RATE)

## One picture: the seconds since the last, and those the graphics chip spent on it, or 0 if it doesn't say.
func feed(took: float, chip: float) -> void:
	# Paused, or behind another window.
	if took > 1.0:
		_forget()
		return
	if _wait > 0.0:
		_wait -= took
		return
	_frames.append(took)
	_chip.append(chip)
	_time += took
	if _time >= JUDGES:
		_judge()
		_forget()

func _forget() -> void:
	_frames.clear()
	_chip.clear()
	_time = 0.0

func _judge() -> void:
	var late: int = 0
	for f: float in _frames:
		if f > share() * LATE:
			late += 1
	var lateness: float = late / float(_frames.size())
	_chip.sort()
	@warning_ignore("integer_division")
	var busy: float = _chip[_chip.size() / 2] / share()
	if lateness > TOO_MANY:
		_easy = 0.0
		# Late with the chip at ease: it is the processor, or a shader being made, and a softer picture would not help.
		if busy > 0.0 and busy < BUSY:
			return
		if _raised:
			_most = scale * STEP
			_raised = false
		_set_scale(maxf(scale * (clampf(sqrt(AIMS / busy), 0.7, STEP) if busy > 0.0 else STEP), minf(least(_for[1]), _most)))
		return
	_easy = _easy + _time if lateness < 0.02 and busy > 0.0 and busy < IDLE else 0.0
	if _easy >= EASE and scale < _most:
		_easy = 0.0
		_raised = true
		_set_scale(minf(scale / STEP, _most))

func _set_scale(to: float) -> void:
	if is_equal_approx(to, scale) and is_equal_approx(to, Settings.scale_limit):
		return
	scale = to
	Settings.scale_limit = to
	Settings.apply_scale()
	_wait = maxf(_wait, SETTLES)
