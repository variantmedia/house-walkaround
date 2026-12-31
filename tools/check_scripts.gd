extends Node
## Loads every script, so that the engine says what it has to say about each. tools/check_scripts.sh listens.

func _ready() -> void:
	var count: int = 0
	for top: String in ["res://scripts", "res://tests", "res://tools"]:
		count += _load_all(top)
	print("%d scripts" % count)
	get_tree().quit()

func _load_all(folder: String) -> int:
	var count: int = 0
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			load(folder.path_join(file))
			count += 1
	for sub: String in DirAccess.get_directories_at(folder):
		count += _load_all(folder.path_join(sub))
	return count
