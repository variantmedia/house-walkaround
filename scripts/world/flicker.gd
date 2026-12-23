extends OmniLight3D
## Firelight: slow breathing with quick flutters.

var _base: float = 0.0
var _t: float = 0.0

func _ready() -> void:
	_base = light_energy
	_t = randf() * 50.0

func _process(delta: float) -> void:
	_t += delta
	light_energy = _base * (0.86 + 0.10 * sin(_t * 5.1) * sin(_t * 3.3) + 0.08 * sin(_t * 13.7) + 0.05 * sin(_t * 23.0))
