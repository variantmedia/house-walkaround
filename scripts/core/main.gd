extends Node3D
## Entry point: hands over to the benchmark or screenshot tour when asked.

func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--benchmark"):
		add_child(Benchmark.new())
	elif args.has("--shots"):
		add_child((load("res://tests/screenshot_tour.gd") as GDScript).new())
	elif args.has("--fly"):
		add_child((load("res://tests/flythrough.gd") as GDScript).new())
	elif args.has("--film"):
		add_child(WalkFilm.new())
	elif args.has("--ui-shots"):
		add_child((load("res://tests/ui_shots.gd") as GDScript).new())
	elif args.has("--audit"):
		add_child((load("res://tests/render_audit.gd") as GDScript).new())
	else:
		add_child(Pace.new())
		add_child(WalkRecorder.new())
