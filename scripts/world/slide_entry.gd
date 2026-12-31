class_name SlideEntry
extends Area3D
## Starts the ride when the player walks into the flume mouth or presses E on it. From beside the tub she first walks
## round to its step, or she would go in through its side.

## How far before the ride's start she lines up with the step, and how far off the middle she may be when she goes in.
const BEFORE: float = 0.62
const ASTRAY: float = 0.35

@export var slide_path: NodePath

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func prompt() -> String:
	return "Ride slide"

## Where to walk next from there to get in over the step, or nowhere if the step is not on her floor.
func way_in(from: Vector3) -> Vector3:
	var slide: Waterslide = get_node(slide_path) as Waterslide
	var start: Vector3 = slide.rider_position(0.0)
	var ahead: Vector3 = (slide.direction_at(0.0) * Vector3(1.0, 0.0, 1.0)).normalized()
	if absf(from.y - start.y) > 0.6:
		return Vector3.INF
	var off: Vector3 = (from - start) * Vector3(1.0, 0.0, 1.0)
	var astray: float = (off - ahead * off.dot(ahead)).length()
	# In front of the step first, and on through as she comes into line with it.
	return start + ahead * lerpf(0.5, -BEFORE, smoothstep(ASTRAY * 0.5, ASTRAY, astray))

func interact(player: Player) -> void:
	player.ride_slide(get_node(slide_path) as Waterslide)

func _on_body_entered(body: Node3D) -> void:
	var player: Player = body as Player
	if player != null and player.is_grounded_state():
		player.ride_slide.call_deferred(get_node(slide_path) as Waterslide)
