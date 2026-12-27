class_name Things
extends Node3D
## Puts a mug, a glass or a book within reach of every seat that has a table beside it, where tools/bake_things.gd
## found room for one.

const SPOTS: String = "res://models/person/things.res"
## Once she is this far away nobody sees that her cup has been filled again.
const AWAY: float = 7.0

static var current: Things

var all: Array[Thing] = []
## Leaves out the house's own.
var bare: bool = false
var _voice: AudioStreamPlayer3D
var _next: float = 3.0

func _enter_tree() -> void:
	current = self

func _exit_tree() -> void:
	if current == self:
		current = null

func _ready() -> void:
	_voice = get_node_or_null(^"Voice")
	if bare or not ResourceLoader.exists(SPOTS):
		return
	for s: Dictionary in (load(SPOTS) as ThingSpots).spots:
		add(s)

func add(s: Dictionary) -> Thing:
	var t: Thing = Thing.of(s["model"], s["at"])
	t.seat = s["seat"]
	t.hand = s["hand"]
	t.over = s.get("over", 0.0)
	add_child(t)
	all.append(t)
	if s.has("under"):
		var pile: Node3D = (load("res://models/things/book_rest.glb") as PackedScene).instantiate()
		add_child(pile)
		pile.global_transform = s["under"]
	return t

func at_seat(eye: Vector3) -> Thing:
	var k: Vector3i = SeatShapes.key(eye)
	for t: Thing in all:
		var by: Vector3i = t.seat - k
		if maxi(absi(by.x), maxi(absi(by.y), absi(by.z))) <= 1:
			return t
	return null

## The small noise of a thing being put down, or of a page.
func sound(at: Vector3, what: StringName) -> void:
	if _voice == null:
		return
	_voice.global_position = at
	_voice.stream = load("res://audio/%s.wav" % what)
	_voice.pitch_scale = randf_range(0.94, 1.06)
	_voice.play()

func _process(delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	_next = 3.0
	var view: Camera3D = get_viewport().get_camera_3d()
	if view == null:
		return
	for t: Thing in all:
		if t.global_position.distance_to(view.global_position) > AWAY:
			t.refill()
