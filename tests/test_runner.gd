extends Node
## Headless test runner. All suites, or only those named after "--":
##   godot --headless --fixed-fps 60 --path . res://tests/test_runner.tscn -- controller
## A single test is suite.test_name.

const SUITES: PackedStringArray = ["controller", "person", "touch", "her_own_body", "weight", "steps", "house", "things", "portrait", "view", "light", "detail", "woods", "world", "interface", "film", "pace"]

func _ready() -> void:
	Settings.persist = false
	InputRouter.simulated = true
	var wanted: PackedStringArray = OS.get_cmdline_user_args()
	var failed: int = 0
	var total: int = 0
	for suite: String in SUITES:
		if not wanted.is_empty() and not Array(wanted).any(func(w: String) -> bool: return w.get_slice(".", 0) == suite):
			continue
		var path: String = "res://tests/test_%s.gd" % suite
		if not ResourceLoader.exists(path):
			continue
		var before: Array[Node] = get_tree().root.get_children()
		var case: TestCase = (load(path) as GDScript).new()
		add_child(case)
		for m: Dictionary in case.get_method_list():
			var test: String = m["name"]
			if not test.begins_with("test_") or not (wanted.is_empty() or wanted.has(suite) or wanted.has("%s.%s" % [suite, test])):
				continue
			case.failures.clear()
			# The plain one has nothing to wait for, but the suites' own do.
			@warning_ignore("redundant_await")
			await case.before_each()
			await case.call(test)
			total += 1
			if case.failures.is_empty():
				print("  ok   %s.%s" % [suite, test])
			else:
				failed += 1
				for f: String in case.failures:
					print("  FAIL %s.%s: %s" % [suite, test, f])
		case.queue_free()
		# The house it played in goes with it, or the next suite would stand in two at once.
		for left: Node in get_tree().root.get_children():
			if not before.has(left):
				left.queue_free()
		InputRouter.clear_simulation()
		Settings.set_preset(Settings.Preset.BALANCED)
		await get_tree().process_frame
		await get_tree().process_frame
	print("%d tests, %d failed" % [total, failed])
	get_tree().quit(1 if failed > 0 else 0)
