extends SceneTree
## Packs what tools/pipeline/person/motion.py wrote into models/person/motion.res.
## Run: godot --headless --path . -s tools/bake_motion.gd

const FROM: String = "/opt/assets/person/motion"

func _initialize() -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FROM + ".json"))
	var bank: MotionBank = MotionBank.new()
	bank.bones = PackedStringArray(info["bones"])
	for c: Dictionary in info["clips"]:
		bank.clips[StringName(c["name"])] = {"at": int(c["at"]), "frames": int(c["frames"]), "cyclic": c["cyclic"], "speed": c["speed"], "stride": c["stride"], "contact": PackedFloat32Array(c["contact"])}
	bank.rotations = FileAccess.get_file_as_bytes(FROM + ".rot").to_float32_array()
	var r: PackedFloat32Array = FileAccess.get_file_as_bytes(FROM + ".root").to_float32_array()
	@warning_ignore("integer_division")
	for i: int in r.size() / 3:
		bank.roots.append(Vector3(r[i * 3], r[i * 3 + 1], r[i * 3 + 2]))
	var e: Error = ResourceSaver.save(bank, "res://models/person/motion.res", ResourceSaver.FLAG_COMPRESS)
	print("motion.res ", error_string(e), " ", bank.clips.size(), " clips, ", bank.roots.size(), " frames")
	quit(0 if e == OK else 1)
