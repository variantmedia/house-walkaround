@tool
extends EditorScenePostImport
## Attaches res://materials/<name>.tres to every imported surface and tags
## colliders with the footstep surface encoded in their node name.

const NO_SHADOW: PackedStringArray = ["glass", "pool_water", "tub_water", "slide_water", "slide_fall", "waterfall", "string_bulb", "lamp_pool", "fire_coal", "start_water", "damp", "glassware", "bottle_glass", "liquor", "shelf_strip", "drink", "person_tear", "person_strands", "person_lashfine"]

func _post_import(scene: Node) -> Object:
	_visit(scene)
	return scene

func _visit(node: Node) -> void:
	var mi: MeshInstance3D = node as MeshInstance3D
	if mi != null and mi.mesh != null:
		# Automatic simplification throws away whole small things, such as a book on a shelf.
		if String(mi.name).begins_with("Books") or String(mi.name).begins_with("Fine"):
			mi.lod_bias = 128.0
		for i: int in mi.mesh.get_surface_count():
			var mat: Material = mi.mesh.surface_get_material(i)
			var key: String = mat.resource_name if mat != null else ""
			var path: String = "res://materials/%s.tres" % key
			if ResourceLoader.exists(path):
				mi.mesh.surface_set_material(i, load(path))
			else:
				push_warning("No material '%s' for %s" % [key, get_source_file()])
			if NO_SHADOW.has(key) and mi.mesh.get_surface_count() == 1:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body: StaticBody3D = node as StaticBody3D
	if body != null and String(body.name).begins_with("col_"):
		body.set_meta(&"surface", StringName(String(body.name).trim_prefix("col_")))
		# Curtains and the like: only the camera minds them.
		if String(body.name).begins_with("col_view"):
			body.collision_layer = 8
	for child: Node in node.get_children():
		_visit(child)
