class_name SlideEntry
extends Area3D
## Starts the ride when the player walks into the flume mouth or presses E on it.

@export var slide_path: NodePath

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func prompt() -> String:
	return "Ride slide"

func interact(player: Player) -> void:
	player.ride_slide(get_node(slide_path) as Waterslide)

func _on_body_entered(body: Node3D) -> void:
	var player: Player = body as Player
	if player != null and player.is_grounded_state():
		player.ride_slide.call_deferred(get_node(slide_path) as Waterslide)
