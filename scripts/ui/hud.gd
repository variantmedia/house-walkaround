extends CanvasLayer
## Centre dot and context prompt. Nothing else stays on screen.

@onready var _dot: Control = $Dot
@onready var _prompt: Label = $Prompt
@onready var _fade: ColorRect = $Fade
@onready var _hint: Label = $Hint
@onready var _tint: ColorRect = $Underwater

var _player: Player
var _dot_shown: float = 0.0

func _ready() -> void:
	_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player != null:
		_player.prompt_changed.connect(_on_prompt)
	_prompt.text = ""
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().has("--no-intro"):
		_fade.hide()
		_hint.hide()
		return
	_hint.text = "WASD to walk, mouse to look, %s to interact\n%s to look closely, wheel to move the view" % [Settings.key_label(&"interact"), Settings.key_label(&"look_close")]
	if DisplayServer.is_touchscreen_available() and OS.has_feature("mobile"):
		_hint.text = "Left thumb walks, right thumb looks"
	var t: Tween = create_tween()
	t.tween_property(_fade, ^"color:a", 0.0, 2.6).from(1.0).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(_fade.hide)
	t.tween_interval(3.0)
	t.tween_property(_hint, ^"modulate:a", 0.0, 1.5)
	t.tween_callback(_hint.hide)

func _on_prompt(text: String) -> void:
	var key: String = Settings.key_label(&"interact")
	_prompt.text = "" if text.is_empty() else ("%s: %s" % [key, text] if not OS.has_feature("mobile") else text)

## The dot is for aiming, so it only shows while she looks closely at something.
func _process(delta: float) -> void:
	var on: bool = _player != null and _player.first_person()
	_dot_shown = move_toward(_dot_shown, 1.0 if on else 0.0, delta * 5.0)
	# Nothing is written over the portrait.
	_prompt.modulate.a = 1.0 - smoothstep(0.02, 0.25, _player.camera.portrait.mix) if _player != null else 1.0
	_dot.modulate.a = _dot_shown * (0.45 if _prompt.text.is_empty() else 1.0)
