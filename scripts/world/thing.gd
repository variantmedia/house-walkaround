class_name Thing
extends Node3D
## Something she can pick up from where she sits: a mug, a glass or a book. It keeps its own drink level and its own
## pages; where it is, and when, is up to PersonThings.

## Where a hand goes round each cup and how thick it is there; its rim; and how full it is, from full to as low as she lets it get.
const CUPS: Dictionary[StringName, Dictionary] = {
	&"mug": {"grip": 0.044, "size": 0.082, "rim": 0.088, "lip": 0.0392, "inner": 0.037, "full": 0.073, "low": 0.034},
	&"wine": {"grip": 0.1495, "size": 0.077, "rim": 0.2078, "lip": 0.0314, "inner": 0.030, "full": 0.150, "low": 0.116},
	&"glass": {"grip": 0.046, "size": 0.0705, "rim": 0.095, "lip": 0.0358, "inner": 0.033, "full": 0.074, "low": 0.034}}
## Thickness, height, width, the rim of the boards, and how high its pages lie when open. From tools/pipeline/things.py.
const BOOKS: Dictionary[StringName, Dictionary] = {
	&"willows": {"t": 0.0220, "h": 0.1917, "d": 0.1334, "lip": 0.0004, "title": "The Wind in the Willows"},
	&"pride": {"t": 0.0251, "h": 0.2113, "d": 0.1396, "lip": 0.0030, "title": "Pride and Prejudice"},
	&"april": {"t": 0.0230, "h": 0.1955, "d": 0.1339, "lip": 0.0030, "title": "The Enchanted April"}}
const NAMES: Dictionary[StringName, String] = {&"mug": "cocoa", &"wine": "wine", &"glass": "water", &"book": "book"}
const PAGES: int = 12
## How a drink rocks in a cup this size, and how soon it is still.
const ROCKS: float = 19.0
const STILLS: float = 2.6

var kind: StringName = &"mug"
var facts: Dictionary = {}
## Where it stands, and which hand it stands on the side of.
var home: Transform3D
var hand: int = 1
var seat: Vector3i
## How high something between it and her stands, such as the arm of her chair.
var over: float = 0.0
## How full: the height of the surface over the foot of the cup.
var level: float = 0.0
## 0 shut, 1 open.
var open: float = 0.0
## The left of the two pages that show.
var page: int = 0
## How far the page she is turning has gone, or below 0.
var turning: float = -1.0

var _slope: Vector2 = Vector2.ZERO
var _slope_speed: Vector2 = Vector2.ZERO
var _was_at: Vector3 = Vector3.INF
var _was_speed: Vector3 = Vector3.ZERO
var _calm: float = 0.0
var _parts: Dictionary[StringName, MeshInstance3D] = {}
var _tipped: float = 0.0
var _steam: Node3D

static func of(model: String, at: Transform3D) -> Thing:
	var t: Thing = Thing.new()
	t.name = model.to_pascal_case()
	var what: StringName = StringName(model.get_slice("_", 0))
	t.kind = what
	t.facts = CUPS[what] if CUPS.has(what) else BOOKS[StringName(model.get_slice("_", 1))]
	t.home = at
	t.add_child((load("res://models/things/%s.glb" % model) as PackedScene).instantiate())
	return t

func _ready() -> void:
	global_transform = home
	for n: Node in find_children("*", "MeshInstance3D", true, false):
		_parts[n.name] = n as MeshInstance3D
		_small(n as MeshInstance3D)
	if is_cup():
		level = facts["full"]
		var under: MeshInstance3D = _parts.get(&"FineCoaster")
		if under != null:
			# Her cup leaves this behind.
			under.top_level = true
			under.global_transform = home
		if kind == &"mug":
			_steam = (load("res://models/props/steam_wisp.glb") as PackedScene).instantiate()
			_steam.scale = Vector3.ONE * 0.5
			add_child(_steam)
			for n: Node in _steam.find_children("*", "MeshInstance3D", true, false):
				_small(n as MeshInstance3D)
	else:
		_parts[&"Leaf"].visible = false
		# It is bent on the graphics card, well outside its own flat box.
		_parts[&"Leaf"].custom_aabb = AABB(Vector3(-0.17, -0.03, -0.13), Vector3(0.34, 0.2, 0.26))
		_parts[&"Leaf"].position.y = height() * 0.5 + 0.0006
		_show_pages()
		set_open(0.0)
	_show_drink(0.0)
	set_process(false)

## Like everything small in the house: no lamp draws its shadow, and far away it isn't drawn at all.
static func _small(m: MeshInstance3D) -> void:
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 13.0
	m.visibility_range_end_margin = 2.0
	m.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

func is_cup() -> bool:
	return CUPS.has(kind)

func label() -> String:
	return NAMES[kind]

func height() -> float:
	return facts["t"]

## Puts it somewhere in the world.
func move_to(at: Transform3D) -> void:
	global_transform = at.orthonormalized()
	if is_cup():
		_calm = 0.0
		set_process(true)

func put_back() -> void:
	move_to(home)
	if not is_cup():
		set_open(0.0)

func _process(delta: float) -> void:
	delta = clampf(delta, 0.001, 0.05)
	var at: Vector3 = global_position
	if not _was_at.is_finite() or at.distance_to(_was_at) > 0.4:
		_was_at = at
		_was_speed = Vector3.ZERO
	var speed: Vector3 = (at - _was_at) / delta
	var push: Vector3 = ((speed - _was_speed) / delta).limit_length(9.0)
	_was_at = at
	_was_speed = speed
	# It piles up behind as the cup sets off, and runs on when it stops.
	_slope_speed += ((Vector2(push.x, push.z) / -9.81 * 0.8 - _slope) * ROCKS * ROCKS - _slope_speed * STILLS) * delta
	_slope = (_slope + _slope_speed * delta).limit_length(0.30)
	_show_drink(_tipped)
	_calm = _calm + delta if push.length() < 0.05 and _slope.length() < 0.002 else 0.0
	if _calm > 0.6:
		set_process(false)
		_was_at = Vector3.INF

## tipped: 1 when it is at her lips and has to reach the rim.
func tip(tipped: float) -> void:
	_tipped = tipped

## How far to tip it before what is left comes to the rim.
func tips_by() -> float:
	return clampf(atan2(float(facts["rim"]) - 0.004 - level, facts["inner"]), 0.12, 0.86)

func drink(share: float) -> void:
	level = maxf(level - (float(facts["full"]) - float(facts["low"])) * share, facts["low"])

func refill() -> void:
	if is_cup() and level < float(facts["full"]):
		level = facts["full"]
		_show_drink(0.0)

func _show_drink(tipped: float) -> void:
	if not is_cup():
		return
	var up: Vector3 = (global_basis.inverse() * Vector3(-_slope.x, 1.0, -_slope.y)).normalized()
	var high: float = up.y * level
	if tipped > 0.0:
		# The lowest place on the rim is where it runs to.
		var low: Vector3 = Vector3(-up.x, 0.0, -up.z).normalized() * float(facts["inner"]) + Vector3.UP * (float(facts["rim"]) - 0.003)
		high = lerpf(high, maxf(high, up.dot(low)), tipped)
	_parts[&"Drink"].set_instance_shader_parameter(&"top", Vector4(up.x, up.y, up.z, high))
	if _parts.has(&"Float"):
		var middle: Vector3 = Vector3.UP * high / maxf(up.y, 0.3)
		_parts[&"Float"].transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), middle.limit_length(float(facts["rim"]) - 0.012))
	if _steam != null:
		_steam.position = Vector3.UP * level

# --- Books ------------------------------------------------------------------------------------

## How the left half lies, in the book's own space: turned about the hinge.
func left_half() -> Transform3D:
	var hinge: Vector3 = Vector3.UP * height() * 0.5
	var q: Basis = Basis(Vector3.BACK, PI * (1.0 - open))
	return Transform3D(q, hinge - q * hinge)

func set_open(o: float) -> void:
	open = clampf(o, 0.0, 1.0)
	_parts[&"Left"].transform = left_half()
	_parts[&"PageLeft"].transform = left_half()
	# Shut, nobody sees them, and they would only fight over the same place.
	_parts[&"PageLeft"].visible = open > 0.01
	_parts[&"PageRight"].visible = open > 0.01

func can_turn() -> bool:
	return page + 3 < PAGES

## 0: still lying on the right; 1: over on the left.
func turn_page(t: float) -> void:
	var leaf: MeshInstance3D = _parts[&"Leaf"]
	if turning < 0.0:
		leaf.set_instance_shader_parameter(&"page", float(page + 1))
		leaf.set_instance_shader_parameter(&"back", float(page + 2))
		leaf.set_instance_shader_parameter(&"wide", leaf_width())
		_parts[&"PageRight"].set_instance_shader_parameter(&"page", float(page + 3))
	turning = clampf(t, 0.0, 1.0)
	leaf.visible = true
	leaf.set_instance_shader_parameter(&"turn", turning)
	if t >= 1.0:
		page += 2
		turning = -1.0
		leaf.visible = false
		_show_pages()

func _show_pages() -> void:
	_parts[&"PageLeft"].set_instance_shader_parameter(&"page", float(page))
	_parts[&"PageRight"].set_instance_shader_parameter(&"page", float(page + 1))

func leaf_width() -> float:
	return float(facts["d"]) - float(facts["lip"])

## The outer edge of a page that has turned so far, in the book's own space. The same sum as shaders/page.gdshader.
func leaf_edge(t: float) -> Vector3:
	var whole: float = PI * smoothstep(0.0, 1.0, t)
	var curl: float = 1.5 * sin(PI * t) * cos(PI * t)
	var p: Vector2 = Vector2.ZERO
	for i: int in 12:
		var a: float = whole + curl * ((i + 0.5) / 12.0 - 0.3)
		p += Vector2(-cos(a), sin(a)) * leaf_width() / 12.0
	return Vector3(p.x, p.y + height() * 0.5 + 0.0006, 0.0)
