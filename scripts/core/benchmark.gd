class_name Benchmark
extends Node
## Flies a fixed route once per preset and writes user://benchmark.txt.
## Start with: Godot --path . -- --benchmark

const SECONDS_PER_LEG: float = 3.0
const WARMUP: float = 3.0
const SECTIONS: Dictionary = {
	"Path": [[Vector3(4.6, 4.2, 31.0), Vector3(3.0, 2.5, 10.0)], [Vector3(2.9, 2.6, 16.0), Vector3(1.0, 2.2, 0.0)], [Vector3(0.6, 2.0, 5.0), Vector3(0.0, 1.8, 0.0)]],
	"Cottage": [[Vector3(0.0, 2.2, -1.2), Vector3(1.5, 1.6, -4.5)], [Vector3(-1.2, 2.2, -5.4), Vector3(2.6, 1.5, -2.5)], [Vector3(0.4, 5.1, -3.2), Vector3(0.0, 4.9, 2.0)]],
	"Pool": [[Vector3(3.0, 2.0, 8.6), Vector3(10.0, 2.0, -3.0)], [Vector3(8.0, 1.4, 6.5), Vector3(12.0, 1.0, -2.0)], [Vector3(15.5, -1.0, 2.0), Vector3(8.0, -1.0, 3.5)]],
}

var _camera: Camera3D
var _report: PackedStringArray = PackedStringArray()
var _printed: int = 0
## Milliseconds the graphics chip and the processor spent drawing a picture of the last section. 0 if the chip doesn't say.
var _spent: Vector2 = Vector2.ZERO

func _ready() -> void:
	Settings.persist = false
	InputRouter.simulated = true
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_camera = Camera3D.new()
	_camera.fov = 62.0
	_camera.near = 0.04
	_camera.far = 4000.0
	add_child(_camera)
	_camera.make_current()
	_run()

func _run() -> void:
	_report.append("Moonlit Cottage benchmark, %s" % Time.get_datetime_string_from_system())
	# The whole screen, as it is played: on a Retina Mac that is several times the dots of the window it opens in.
	Settings.fullscreen = not OS.get_cmdline_user_args().has("windowed")
	Settings.commit()
	for i: int in 90:
		await get_tree().process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_report.append("%s, %s, Godot %s, window %s, screen %.0f Hz" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), Engine.get_version_info()["string"], DisplayServer.window_get_size(), DisplayServer.screen_get_refresh_rate()])
	for preset: int in [Settings.Preset.PERFORMANCE, Settings.Preset.BALANCED, Settings.Preset.HIGH]:
		Settings.set_preset(preset as Settings.Preset)
		# Where Pace starts from; it isn't here to move it while this is timed.
		Settings.scale_limit = Pace.opening(DisplayServer.window_get_size(), Settings.graphics["render_scale"]) if Pace.holds() else 1.0
		Settings.apply_window()
		Engine.max_fps = 0
		_report.append("")
		_report.append("%s (render scale %.2f)" % [Settings.PRESET_NAMES[preset], get_viewport().scaling_3d_scale])
		_report.append("  %-9s %8s %8s %9s %9s %7s %8s %7s" % ["section", "avg fps", "1% low", "avg ms", "worst ms", "draws", "chip ms", "cpu ms"])
		var spent: Vector2 = Vector2.ZERO
		var everything: PackedFloat32Array = PackedFloat32Array()
		for section: String in SECTIONS:
			var times: PackedFloat32Array = await _fly(SECTIONS[section])
			everything.append_array(times)
			spent += _spent / SECTIONS.size()
			_report.append(_line(section, times))
			_save()
		_spent = spent
		_report.append(_line("overall", everything))
		_save()
	print("Saved to ", ProjectSettings.globalize_path("user://benchmark.txt"))
	get_tree().quit()

## Prints and saves what is new, so stopping early keeps the finished sections.
func _save() -> void:
	print("\n".join(_report.slice(_printed)))
	_printed = _report.size()
	var f: FileAccess = FileAccess.open("user://benchmark.txt", FileAccess.WRITE)
	f.store_string("\n".join(_report) + "\n")

func _fly(route: Array) -> PackedFloat32Array:
	var times: PackedFloat32Array = PackedFloat32Array()
	_place(route, 0.0)
	var warm: float = 0.0
	while warm < WARMUP:
		await get_tree().process_frame
		warm += get_process_delta_time()
	var t: float = 0.0
	var total: float = SECONDS_PER_LEG * route.size()
	var last: int = Time.get_ticks_usec()
	_spent = Vector2.ZERO
	while t < total:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		var dt: float = (now - last) / 1.0e6
		last = now
		times.append(dt * 1000.0)
		var view: RID = get_viewport().get_viewport_rid()
		_spent += Vector2(RenderingServer.viewport_get_measured_render_time_gpu(view), RenderingServer.viewport_get_measured_render_time_cpu(view))
		t += dt
		_place(route, minf(t / total, 1.0) * (route.size() - 1))
	_spent /= times.size()
	return times

func _place(route: Array, at: float) -> void:
	var i: int = mini(int(at), route.size() - 2)
	var k: float = smoothstep(0.0, 1.0, at - i)
	_camera.global_position = (route[i][0] as Vector3).lerp(route[i + 1][0], k)
	_camera.look_at((route[i][1] as Vector3).lerp(route[i + 1][1], k))

func _line(section: String, times: PackedFloat32Array) -> String:
	var sorted: PackedFloat32Array = times.duplicate()
	sorted.sort()
	var total: float = 0.0
	for t: float in sorted:
		total += t
	@warning_ignore("integer_division")
	var slow: int = maxi(1, sorted.size() / 100)
	var slow_total: float = 0.0
	for i: int in slow:
		slow_total += sorted[sorted.size() - 1 - i]
	var average: float = total / sorted.size()
	var draws: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	return "  %-9s %8.1f %8.1f %9.2f %9.2f %7d %8.2f %7.2f" % [section, 1000.0 / average, 1000.0 / (slow_total / slow), average, sorted[-1], draws, _spent.x, _spent.y]
