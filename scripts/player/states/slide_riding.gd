extends PlayerState
## Follows the waterslide's curve. The same curve generates the visible flume.

const LOOK_LIMIT: float = 1.2

var slide: Waterslide
var progress: float = 0.0
var speed: float = 0.0
var _yaw_offset: float = 0.0
var _ride_yaw: float = 0.0
var _ride_pitch: float = 0.0

func begin(target: Waterslide) -> void:
	slide = target
	progress = 0.0
	speed = 1.6
	_yaw_offset = 0.0

func enter(_previous: StringName) -> void:
	player.set_solid(false)
	player.global_position = slide.rider_position(0.0)
	player.slide_started.emit()
	var d: Vector3 = slide.direction_at(0.3)
	_ride_yaw = atan2(-d.x, -d.z)
	_ride_pitch = 0.0
	player.pitch = 0.0
	player.head_height_target = Player.SEATED_EYE

func exit(_next: StringName) -> void:
	player.set_solid(true)
	player.camera_roll_target = 0.0
	player.head_height_target = Player.EYE_HEIGHT
	player.slide_ended.emit()

func apply_look(look: Vector2) -> void:
	_yaw_offset = clampf(_yaw_offset - look.x, -LOOK_LIMIT, LOOK_LIMIT)
	player.pitch = clampf(player.pitch - look.y, -0.7, 0.7)

func physics_update(delta: float) -> void:
	var d: Vector3 = slide.direction_at(progress)
	speed += (player.gravity * -d.y * 0.62 - 0.035 * speed * speed) * delta
	speed = clampf(speed, 1.6, slide.max_speed)
	progress += speed * delta
	if progress >= slide.length():
		var out: Vector3 = slide.direction_at(slide.length())
		player.global_position = slide.rider_position(slide.length())
		player.velocity = Vector3(out.x, minf(out.y, -0.12), out.z).normalized() * speed
		player.rotation.y = _ride_yaw + _yaw_offset
		player.change_state(&"Falling")
		return
	player.global_position = slide.rider_position(progress)
	player.velocity = d * speed
	# Look a little ahead so the view leads into each bend.
	var ahead: Vector3 = slide.direction_at(progress + 1.1 + speed * 0.12)
	var smooth: float = 1.0 - exp(-7.0 * delta)
	_ride_yaw = lerp_angle(_ride_yaw, atan2(-ahead.x, -ahead.z), smooth)
	_yaw_offset = lerpf(_yaw_offset, 0.0, delta * 0.35)
	player.rotation.y = _ride_yaw + _yaw_offset
	player.camera_roll_target = clampf(slide.bank_at(progress) * 0.3, -0.12, 0.12)
