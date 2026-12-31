extends PlayerState
## Gets onto the waterslide and follows its curve down. The same curve generates the visible flume.

const LOOK_LIMIT: float = 2.6
const SETTLE_TIME: float = 0.55
## She lets go at this pace, and the water has taken hold of her this many seconds later.
const SETS_OFF: float = 0.45
const TAKES_HOLD: float = 1.3

var slide: Waterslide
var progress: float = 0.0
var speed: float = 0.0
## Still getting on.
var boarding: bool = false
var _yaw_offset: float = 0.0
var _ride_yaw: float = 0.0
## Where the player stood when the ride began, relative to its start. Eased away as they sit down.
var _offset: Vector3 = Vector3.ZERO
var _settle: float = 0.0
var _going: float = 0.0
## Which way to look to watch her come down, all along the slide.
var _view: RideView

func begin(target: Waterslide) -> void:
	slide = target
	progress = 0.0
	speed = 1.6
	_yaw_offset = 0.0
	_going = INF

func enter(_previous: StringName) -> void:
	player.set_solid(false)
	player.velocity = Vector3.ZERO
	boarding = player.person != null and player.person.mount(slide)
	_view = null
	if player.person != null and not player.first_person():
		_view = RideView.new(slide, player.camera)
	if boarding:
		progress = slide.sits_at
		speed = SETS_OFF
		_going = 0.0
		_offset = Vector3.ZERO
		if _view != null:
			# Round to the front while she climbs in, on the open side.
			var from: float = player.rotation.y
			player.camera.director.show(Director.Shot.new(&"slide", _watching, _tipping).hold().from(1.9, 0.0).at_pace(2.6, 1.9).over_water().round_by(_view.way_round(from, slide.rider_position(slide.sits_at))))
	else:
		_offset = player.global_position - slide.rider_position(0.0)
		if _offset.length() > 1.5:
			_offset = Vector3.ZERO
		player.global_position = slide.rider_position(0.0) + _offset
		_set_off()
	_settle = 1.0
	# Turn from where the player is looking to the way down.
	_ride_yaw = player.rotation.y
	player.head_height_target = Player.SEATED_EYE

func exit(_next: StringName) -> void:
	player.set_solid(true)
	player.camera_roll_target = 0.0
	player.head_height_target = Player.EYE_HEIGHT
	player.slide_ended.emit()

func apply_look(look: Vector2) -> void:
	if player.first_person():
		_yaw_offset = clampf(_yaw_offset - look.x, -LOOK_LIMIT, LOOK_LIMIT)
	else:
		player.rotate_y(-look.x)
	player.pitch = clampf(player.pitch - look.y, -0.9, 0.7)

func physics_update(delta: float) -> void:
	if boarding:
		if player.person.acting() == &"mount":
			player.global_position = player.person.position_now()
			return
		boarding = false
		player.global_position = slide.rider_position(progress)
		_set_off()
	var d: Vector3 = slide.direction_at(progress)
	_going += delta
	speed += (player.gravity * -d.y * 0.62 - 0.035 * speed * speed) * delta
	speed = clampf(speed, lerpf(SETS_OFF, 1.6, smoothstep(0.0, TAKES_HOLD, _going)), slide.max_speed)
	progress += speed * delta
	if progress >= slide.length():
		var out: Vector3 = slide.direction_at(slide.length())
		player.global_position = slide.rider_position(slide.length())
		player.velocity = Vector3(out.x, minf(out.y, -0.12), out.z).normalized() * speed
		if _view != null and player.camera.director.is_showing(&"slide"):
			player.camera.director.show(Director.Shot.new(&"splash", _view.last(), player.looks_under.bind(-0.20)).hold().from(3.1, 0.0).at_pace(1.9).over_water())
		player.change_state(&"Falling")
		return
	_settle = move_toward(_settle, 0.0, delta / SETTLE_TIME)
	player.global_position = slide.rider_position(progress) + _offset * smoothstep(0.0, 1.0, _settle)
	player.velocity = d * speed
	if player.first_person():
		# Look a little ahead so the view leads into each bend.
		var ahead: Vector3 = slide.direction_at(progress + 1.1 + speed * 0.12)
		_ride_yaw = lerp_angle(_ride_yaw, atan2(-ahead.x, -ahead.z), 1.0 - exp(-7.0 * delta))
		_yaw_offset = lerpf(_yaw_offset, 0.0, delta * 0.35)
		player.rotation.y = _ride_yaw + _yaw_offset
		player.camera_roll_target = clampf(slide.bank_at(progress) * 0.3, -0.12, 0.12)
	else:
		_ride_yaw = player.rotation.y
		_yaw_offset = 0.0
		player.camera_roll_target = 0.0

func _set_off() -> void:
	player.slide_started.emit()
	if _view != null:
		player.camera.director.show(Director.Shot.new(&"slide", _watching, _tipping).hold().from(2.75, 0.0).at_pace(4.2, 3.2).over_water())

func _watching() -> float:
	return _view.yaw_at(progress + speed * 0.22)

func _tipping() -> float:
	return _view.pitch_at(progress + speed * 0.3)
