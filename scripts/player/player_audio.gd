extends Node3D
## Footsteps by surface, landing thumps, slide rush and the underwater bed.

const SURFACES: Dictionary = {&"stone": "stone", &"tile": "stone", &"wood": "wood", &"grass": "grass", &"leaves": "grass", &"water": "water", &"soil": "grass"}

var _streams: Dictionary = {}
@onready var _player: Player = get_parent()
@onready var _step: AudioStreamPlayer3D = $Step
@onready var _under: AudioStreamPlayer = $Underwater
@onready var _slide: AudioStreamPlayer = $Slide

func _ready() -> void:
	for kind: String in ["stone", "wood", "grass", "water"]:
		var r: AudioStreamRandomizer = AudioStreamRandomizer.new()
		r.random_pitch = 1.12
		r.random_volume_offset_db = 2.5
		for i: int in 4:
			r.add_stream(-1, load("res://audio/step_%s_%d.wav" % [kind, i]))
		_streams[kind] = r
	_player.stepped.connect(_on_step)
	_player.landed.connect(_on_landed)
	_player.submerged_changed.connect(_on_submerged)
	_player.slide_started.connect(func() -> void: _slide.play())
	_player.slide_ended.connect(func() -> void: _slide.stop())

func _process(_delta: float) -> void:
	if _slide.playing:
		var pace: float = clampf(_player.velocity.length() / 7.0, 0.2, 1.0)
		_slide.volume_db = linear_to_db(pace * 0.8)
		_slide.pitch_scale = lerpf(0.8, 1.25, pace)

func _on_step(surface: StringName, running: bool) -> void:
	_play(surface, -4.0 if running else -10.0)

func _on_landed(speed: float) -> void:
	if speed > 1.5:
		_play(_player.surface_below(), lerpf(-10.0, 0.0, clampf(speed / 7.0, 0.0, 1.0)))

func _play(surface: StringName, volume: float) -> void:
	if not Settings.footsteps:
		return
	_step.stream = _streams[SURFACES.get(surface, "stone")]
	_step.volume_db = volume
	_step.play()

func _on_submerged(under: bool) -> void:
	if under:
		_under.play()
	else:
		_under.stop()
