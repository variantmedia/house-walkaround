class_name JoinedUp
extends RefCounted
## Draws the joined pieces of models/joined.res in place of what they are made from: see joined.gd.
##
## They go straight to the renderer and are not in the scene, and what they stand for stays there as it was, only not
## drawn. So nothing else has to know: what she touches, hears and bumps into is found by the same meshes as before.

## The layer of the joined furniture. The reflections of the rooms, which reach only twenty layers, don't have it: they
## have the furniture itself.
const FAR: int = 1 << 20
## How far from a storey its furniture gives way to the joined kind, and how much nearer it comes back.
const AWAY: float = 8.0
const BACK: float = 0.6

## Off for the tools that measure the furniture.
static var in_use: bool = true

## One storey's furniture.
class Storey:
	var piece: RID
	var box: AABB
	var things: Array[MeshInstance3D] = []
	var surfaces: int = 0
	var on: bool = false

## The joined furniture, for tests.
var storeys: Array[Storey] = []

var _pieces: Array[RID] = []
var _all: Joined
## Each instance with a picture -> its mesh.
var _drawn: Dictionary[RID, Mesh] = {}
var _sightlines: Sightlines

## world: what the paths in the file start from. apart: whether each thing has to be drawn by itself, as on the Mobile
## renderer, which lights each with only the nearest eight lamps.
func start(world: Node3D, sightlines: Sightlines, apart: bool) -> void:
	if not in_use or not ResourceLoader.exists(Joined.PATH):
		return
	_all = load(Joined.PATH) as Joined
	if _all == null:
		return
	_sightlines = sightlines
	var space: RID = world.get_world_3d().scenario
	for one: Dictionary in _all.shadows:
		_add(one["mesh"], space, one["layers"], RenderingServer.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	for path: NodePath in _all.cast:
		var m: MeshInstance3D = world.get_node_or_null(path) as MeshInstance3D
		if m != null:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if apart:
		return
	for one: Dictionary in _all.always:
		_drawn[_add(one["mesh"], space, one["layers"], RenderingServer.SHADOW_CASTING_SETTING_OFF)] = one["mesh"]
	for path: NodePath in _all.drawn:
		var m: MeshInstance3D = world.get_node_or_null(path) as MeshInstance3D
		if m != null:
			RenderingServer.instance_set_visible(m.get_instance(), false)
	for one: Dictionary in _all.distant:
		var s: Storey = Storey.new()
		s.box = one["box"]
		for path: NodePath in one["things"]:
			var m: MeshInstance3D = world.get_node_or_null(path) as MeshInstance3D
			if m != null:
				s.things.append(m)
		s.surfaces = (one["mesh"] as Mesh).get_surface_count()
		s.piece = _add(one["mesh"], space, FAR, RenderingServer.SHADOW_CASTING_SETTING_OFF)
		RenderingServer.instance_set_visible(s.piece, false)
		_drawn[s.piece] = one["mesh"]
		storeys.append(s)
	# The lamps light the joined furniture as they do the rest.
	for n: Node in world.find_children("*", "Light3D", true, false):
		var lamp: Light3D = n as Light3D
		if lamp.light_cull_mask & Sightlines.INDOOR != 0:
			lamp.light_cull_mask |= FAR | Sightlines.UNSEEN
		if lamp.shadow_caster_mask & Sightlines.INDOOR != 0:
			lamp.shadow_caster_mask |= Sightlines.UNSEEN

func _add(mesh: Mesh, space: RID, layers: int, shadow: RenderingServer.ShadowCastingSetting) -> RID:
	var piece: RID = RenderingServer.instance_create2(mesh.get_rid(), space)
	RenderingServer.instance_set_layer_mask(piece, layers)
	RenderingServer.instance_geometry_set_cast_shadows_setting(piece, shadow)
	RenderingServer.instance_geometry_set_flag(piece, RenderingServer.INSTANCE_FLAG_USE_BAKED_LIGHT, layers != FAR)
	_pieces.append(piece)
	return piece

## Puts on the plain materials or the lived-in ones, whichever the rest of the house has.
func dress(finish: Finish) -> void:
	for piece: RID in _drawn:
		var mesh: Mesh = _drawn[piece]
		for i: int in mesh.get_surface_count():
			RenderingServer.instance_set_surface_override_material(piece, i, finish.worn(mesh.surface_get_material(i)).get_rid())

## Just before each picture is drawn, after the sightlines. at: where the view is.
func update(at: Vector3) -> void:
	for s: Storey in storeys:
		var off: float = at.distance_to(at.clamp(s.box.position, s.box.end))
		var on: bool = off > AWAY - (BACK if s.on else 0.0)
		if on:
			# With most of it out of sight, or gone in the distance, the few that are left are less to draw.
			var reach: float = s.things[0].visibility_range_end if not s.things.is_empty() else 0.0
			var left: int = 0
			for m: MeshInstance3D in s.things:
				left += 0 if _sightlines.is_left_out(m) else m.mesh.get_surface_count()
			on = left > s.surfaces and at.distance_to(s.box.get_center()) < reach
		if on == s.on:
			continue
		s.on = on
		RenderingServer.instance_set_visible(s.piece, on)
		_sightlines.stand_in(s.things, on)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for piece: RID in _pieces:
			RenderingServer.free_rid(piece)
