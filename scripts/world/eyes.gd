class_name Eyes
extends RefCounted
## Two things that depend on which lamps are near her.
##
## How bright the picture is: eyes that have been in a lamplit room find the garden dark, and the room dazzling when
## they come back in. It adds up the light that reaches where she stands and lets the picture settle to suit it, slowly.
## It is worked out here rather than read back from the picture, so it costs next to nothing and can't pump when the
## view swings past a lamp.
##
## And which lamps cast shadows: only a few may, so it is the ones that light her now, not the same few all evening.

## The light the picture is made for: about what there is by the lanterns of the garden.
const USUAL: float = 1.1
## How far the picture goes to meet the light: 0 not at all, 1 all the way.
const MEETS: float = 0.65
const LEAST: float = 0.56
const MOST: float = 1.18
## How fast eyes get used to more light and to less, a second.
const TO_BRIGHT: float = 1.1
const TO_DARK: float = 0.45
## A lamp has to matter this much more than one that already has a shadow to take it over.
const HOLDS_ON: float = 1.35
## How fast a shadow comes and goes, a second.
const FADES: float = 2.2

## What the picture's brightness is multiplied by.
var exposure: float = 1.0
## The light where she is.
var level: float = USUAL

var _tree: SceneTree
var _lights: Array[Light3D] = []
var _zone: Dictionary[Light3D, int] = {}
var _zones: LightZones
var _next: float = 0.0
var _settled: bool = false
var _was: Vector3 = Vector3.INF
var _casting: Array[Light3D] = []
var _shades: Dictionary[Light3D, float] = {}

func _init(tree: SceneTree) -> void:
	_tree = tree

## Once a frame.
func update(player: Player, delta: float) -> void:
	if player == null or not player.is_inside_tree():
		return
	var at: Vector3 = player.global_position + Vector3.UP * 1.3
	# Put somewhere else: eyes have had time to settle on the way.
	if _was.distance_to(at) > 3.0:
		_settled = false
	_was = at
	_next -= delta
	if _next <= 0.0 or not _settled:
		_next = 0.2
		_gather()
		level = _light_at(at)
		_choose(at)
	var want: float = 1.0
	if Settings.graphics.get("eyes", false) and player.water == null:
		want = clampf(pow(USUAL / maxf(level, 0.02), MEETS), LEAST, MOST)
	exposure = want if not _settled else lerpf(exposure, want, 1.0 - exp(-(TO_BRIGHT if want < exposure else TO_DARK) * delta))
	_fade(delta if _settled else 1000.0)
	_settled = true

func _gather() -> void:
	if not _lights.is_empty():
		return
	_zones = _tree.root.find_children("*", "LightZones", true, false).pop_front() as LightZones
	for n: Node in _tree.root.find_children("*", "Light3D", true, false):
		var l: Light3D = n as Light3D
		if l is DirectionalLight3D:
			continue
		_lights.append(l)
		_zone[l] = _zone_of(l.global_position)
		if l.is_in_group(&"shadow_lamp"):
			_shades[l] = l.shadow_opacity
			if l.shadow_enabled:
				_casting.append(l)

func _zone_of(at: Vector3) -> int:
	if _zones != null:
		for i: int in _zones.zones.size():
			if _zones.zones[i].has_point(at):
				return i
	return -1

## How strongly a lamp shines on a place.
static func reaches(l: Light3D, at: Vector3) -> float:
	var reach: float = (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range if l is SpotLight3D else 0.0
	var far: float = l.global_position.distance_to(at)
	if far >= reach or not l.is_visible_in_tree():
		return 0.0
	var fall: float = maxf(1.0 - pow(far / reach, 4.0), 0.0)
	return l.light_energy * l.light_color.srgb_to_linear().get_luminance() * fall * fall / maxf(far, 0.6)

func _light_at(at: Vector3) -> float:
	var zone: int = _zone_of(at)
	var sum: float = 0.12
	for l: Light3D in _lights:
		# Lamps on the far side of a wall are not in her eyes.
		if is_instance_valid(l) and _zone[l] == zone:
			sum += reaches(l, at)
	return sum

## Gives the shadows there are to the lamps that matter most to where she stands.
func _choose(at: Vector3) -> void:
	var budget: int = int(Settings.graphics["lamp_shadows"])
	var zone: int = _zone_of(at)
	var worth: Dictionary[Light3D, float] = {}
	var order: Array[Light3D] = []
	for l: Light3D in _shades:
		if not is_instance_valid(l):
			continue
		var near: float = l.global_position.distance_to(at)
		# One in the next room still counts a little: it can be seen through the door.
		worth[l] = (l.light_energy if l.is_visible_in_tree() else 0.0) / (1.0 + near * near * 0.15) * (1.0 if _zone[l] == zone else 0.25) * (HOLDS_ON if _casting.has(l) else 1.0)
		order.append(l)
	order.sort_custom(func(a: Light3D, b: Light3D) -> bool: return worth[a] > worth[b])
	_casting = order.slice(0, budget)

func _fade(delta: float) -> void:
	var going: int = 0
	for l: Light3D in _shades:
		if is_instance_valid(l) and l.shadow_enabled and not _casting.has(l):
			l.shadow_opacity = move_toward(l.shadow_opacity, 0.0, delta * FADES)
			if l.shadow_opacity <= 0.0:
				l.shadow_enabled = false
			else:
				going += 1
	for l: Light3D in _casting:
		if not is_instance_valid(l):
			continue
		# It waits for one to finish, so that there are never more than the setting allows.
		if not l.shadow_enabled:
			if going > 0:
				continue
			l.shadow_opacity = 0.0
			l.shadow_enabled = true
		l.shadow_opacity = move_toward(l.shadow_opacity, _shades[l], delta * FADES)

## The lamps that cast shadows now, for tests.
func casting() -> Array[Light3D]:
	return _casting

## After the setting changed: choose again at once.
func again() -> void:
	_settled = false
