extends CanvasLayer
## F3: frame rate, frame time and render counters. Again: also everything the person can touch, drawn in the world.

var _touches: ContactView
var _times: PackedFloat32Array = PackedFloat32Array()
@onready var _label: Label = $Panel/Label

func _ready() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_overlay"):
		if not visible:
			show()
		elif _touches == null:
			_touches = ContactView.new()
			get_tree().current_scene.add_child(_touches)
		else:
			_touches.queue_free()
			_touches = null
			hide()

func _process(delta: float) -> void:
	_times.append(delta * 1000.0)
	if _times.size() > 120:
		_times.remove_at(0)
	if not visible:
		return
	var total: float = 0.0
	var worst: float = 0.0
	for t: float in _times:
		total += t
		worst = maxf(worst, t)
	var player: Player = get_tree().get_first_node_in_group(&"player") as Player
	_label.text = "%d FPS   %.1f ms   worst %.1f ms\ndraw calls %d   objects %d   primitives %.2f M\nvideo memory %d MB   physics %.2f ms\n%s   %s\n%s, %s, scale %.2f" % [
		Engine.get_frames_per_second(), total / _times.size(), worst,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		player.state_name() if player != null else &"-", player.global_position.snappedf(0.01) if player != null else Vector3.ZERO,
		RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), get_viewport().scaling_3d_scale]
