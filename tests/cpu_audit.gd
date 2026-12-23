extends SceneTree
## Developer check of CPU-side cost without a renderer:
##   godot --headless --path . -s tests/cpu_audit.gd

func _initialize() -> void:
	var began: int = Time.get_ticks_msec()
	var world: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	print("load and instantiate: %d ms" % (Time.get_ticks_msec() - began))
	root.add_child(world)
	for i: int in 120:
		await physics_frame
	var script: float = 0.0
	var physics: float = 0.0
	for i: int in 240:
		await physics_frame
		script += Performance.get_monitor(Performance.TIME_PROCESS)
		physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	print("nodes: %d" % Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	print("process: %.2f ms, physics: %.2f ms per tick" % [script / 240.0 * 1000.0, physics / 240.0 * 1000.0])
	print("static memory: %.0f MB" % (Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0))
	for type: String in ["MeshInstance3D", "MultiMeshInstance3D", "OmniLight3D", "SpotLight3D", "AudioStreamPlayer3D", "ReflectionProbe", "GPUParticles3D"]:
		print("%s: %d" % [type, world.find_children("*", type, true, false).size()])
	quit()
