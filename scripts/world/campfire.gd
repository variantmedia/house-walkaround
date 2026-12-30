class_name Campfire
extends Fireplace
## A fire pit in the open: the same simulated fire, but the wind reaches it from
## every side. From across the garden a much cheaper flame stands in for it.

const NEAR: float = 13.0

@export var far_flames: MeshInstance3D
@export var plume: MeshInstance3D

## Wind at the fire in m/s, for tests and tuning.
var breeze: Vector2 = Vector2.ZERO

func _ready() -> void:
	super()
	var centre: Vector3 = global_position
	for p: GPUParticles3D in [sparks, burst_sparks, ash]:
		(p.process_material as ShaderMaterial).set_shader_parameter(&"pit", Vector4(centre.x, centre.z, 0.47, centre.y + 0.015))

func _watch(away: float) -> void:
	sim.running = away < 4.0 or (away < NEAR and view_check.is_on_screen())
	var close: bool = away < NEAR and sim.is_ready()
	flames.visible = close
	far_flames.visible = not close
	plume.visible = away < 45.0

func _gustiness() -> float:
	return Breeze.current.gust_now() if Breeze.current != null else super()

func _weather(delta: float, gust: float) -> void:
	# The same wind that is bending the trees and flowers; stirring adds a puff of its own.
	var blow: Vector2 = Breeze.current.at(global_position) if Breeze.current != null else Vector2.from_angle(Breeze.BEARING) * Breeze.strength(gust)
	var extra: float = 0.7 * _gust
	breeze = breeze.lerp((blow + Vector2.from_angle(blow.angle()) * extra + passing * 0.6).limit_length(1.35), 1.0 - exp(-delta * 4.0))
	sim.wind = breeze
	for p: GPUParticles3D in [sparks, burst_sparks, ash]:
		(p.process_material as ShaderMaterial).set_shader_parameter(&"wind", breeze)
	var smoke: ShaderMaterial = plume.get_active_material(0) as ShaderMaterial
	smoke.set_shader_parameter(&"drift", breeze * 0.16)
	if far_flames.visible:
		var m: ShaderMaterial = far_flames.get_active_material(0) as ShaderMaterial
		m.set_shader_parameter(&"lean", breeze * 0.35)
		m.set_shader_parameter(&"surge", 0.75 + 0.35 * blaze)
