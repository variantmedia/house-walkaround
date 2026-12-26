class_name ContactView
extends MeshInstance3D
## Draws everything in contacts.res where it is: handrails yellow, things to take hold of pink, edges to lean on
## blue (made for it), orange (chair backs) or green (found by feel), door frames white. Lines point the way a hand comes from.
## Moves with the doors. Shown by pressing F3 twice, or by tests/person_film.gd with touches=1.

const PATH: String = "res://models/person/contacts.res"

var world: Node
var contacts: Contacts
var _lines: ImmediateMesh = ImmediateMesh.new()

func _ready() -> void:
	contacts = load(PATH) as Contacts
	if world == null:
		world = get_tree().current_scene
	mesh = _lines
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 1000.0
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = Color(0.9, 0.9, 0.9)
	material_override = m

func _process(_delta: float) -> void:
	_lines.clear_surfaces()
	_lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: Dictionary in contacts.rails:
		var p: PackedVector3Array = r["points"]
		for i: int in p.size() - 1:
			_bar(p[i], p[i + 1], 0.006, Color(1.0, 0.8, 0.1))
		for q: Vector3 in p:
			_bar(q, q + (r["out"] as Vector3) * 0.03, 0.004, Color(1.0, 0.8, 0.1))
	for r: Dictionary in contacts.rests:
		var c: Color = Color(0.2, 0.9, 0.35) if r["kind"] == &"top" else Color(1.0, 0.5, 0.1) if r["kind"] == &"back" else Color(0.25, 0.6, 1.0)
		var side: Vector3 = Vector3.UP.cross(r["out"]) * 0.05
		_bar((r["at"] as Vector3) - side, (r["at"] as Vector3) + side, 0.006, c)
		_bar(r["at"], (r["at"] as Vector3) + (r["out"] as Vector3) * 0.05, 0.004, c)
	for r: Dictionary in contacts.jambs:
		_bar(r["at"], (r["at"] as Vector3) + Vector3.UP * 1.5, 0.006, Color.WHITE)
		_bar((r["at"] as Vector3) + Vector3.UP * 1.3, (r["at"] as Vector3) + Vector3.UP * 1.3 + (r["out"] as Vector3) * 0.08, 0.004, Color.WHITE)
	for h: Dictionary in contacts.holds:
		var n: Node3D = world.get_node_or_null(NodePath(String(h["owner"]))) as Node3D
		if n == null:
			continue
		var at: Vector3 = n.global_transform * (h["at"] as Vector3)
		var way: Vector3 = (n.global_basis * (h["out"] as Vector3)).normalized()
		var along: Vector3 = (n.global_basis * (h["along"] as Vector3)).normalized()
		_bar(at, at + way * 0.06, 0.004, Color(1.0, 0.25, 0.7))
		_bar(at - along * 0.025, at + along * 0.025, 0.006, Color(1.0, 0.25, 0.7))
	_lines.surface_end()

## A thin three-sided stick: lines are one pixel wide and vanish in a screenshot.
func _bar(a: Vector3, b: Vector3, w: float, c: Color) -> void:
	var d: Vector3 = (b - a).normalized()
	var u: Vector3 = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var v: Vector3 = d.cross(u)
	var ring: Array[Vector3] = [u * w, (-u * 0.5 + v * 0.866) * w, (-u * 0.5 - v * 0.866) * w]
	_lines.surface_set_color(c)
	for i: int in 3:
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % 3]
		for x: Vector3 in [a + p, b + p, b + q, a + p, b + q, a + q, a + p, a + q, a, b + q, b + p, b]:
			_lines.surface_add_vertex(x)
