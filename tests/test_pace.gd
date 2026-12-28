extends TestCase
## Balanced keeps an even 60 by drawing softer, only when that helps, and without hunting up and down.

const RETINA: Vector2 = Vector2(3024, 1964)

var pace: Pace
var changes: int = 0

func before_each() -> void:
	if pace != null:
		pace.free()
	Settings.set_preset(Settings.Preset.BALANCED)
	pace = Pace.new()
	add_child(pace)
	pace.set_process(false)
	_start(RETINA)

func _start(size: Vector2) -> void:
	pace._for = [true, size, 0.8]
	pace._most = 0.8
	pace._set_scale(Pace.opening(size, 0.8))
	changes = 0

## Plays for some seconds on a graphics chip that needs `fixed` ms, and `each` more for a million dots, and gives the share of
## late pictures over the last five. The screen shows a picture every 60th of a second or waits for the next.
func _play(seconds: float, fixed: float, each: float, processor: float = 5.0, tells: bool = true) -> float:
	var late: int = 0
	var all: int = 0
	var time: float = 0.0
	while time < seconds:
		var chip: float = fixed + each * pace.scale * pace.scale * RETINA.x * RETINA.y / 1.0e6
		var took: float = ceilf(maxf(chip, processor) / 1000.0 * 60.0) / 60.0
		var was: float = pace.scale
		pace.feed(took, chip / 1000.0 if tells else 0.0)
		changes += 1 if pace.scale != was else 0
		time += took
		if time > seconds - 5.0:
			all += 1
			late += 1 if took > 0.02 else 0
	return late / float(all)

func test_a_retina_screen_starts_with_no_more_to_draw() -> void:
	for size: Vector2 in [Vector2(2560, 1600), RETINA, Vector2(3456, 2234)]:
		var s: float = Pace.opening(size, 0.8)
		check(size.x * size.y * s * s < 2.1e6, "%s draws %.1f million dots" % [size, size.x * size.y * s * s / 1e6])
		check(s >= 0.5, "%s starts as soft as %.2f" % [size, s])
	check(is_equal_approx(Pace.opening(Vector2(1600, 900), 0.8), 0.8), "the small window changed")
	check(is_equal_approx(Pace.opening(Vector2(3024, 1964), 0.45), 0.45), "it went sharper than asked")

func test_a_slow_chip_is_given_less() -> void:
	check(_play(20.0, 6.0, 7.0) == 0.0, "still late at scale %.2f" % pace.scale)
	check(changes <= 3, "it changed %d times" % changes)
	check(pace.scale > 0.45, "it went as soft as %.2f" % pace.scale)
	check(is_equal_approx(Settings.scale_limit, pace.scale), "the setting is %.2f" % Settings.scale_limit)

func test_it_stops_at_the_softest() -> void:
	_play(60.0, 30.0, 10.0)
	check(is_equal_approx(pace.scale, Pace.least(RETINA)), "it ended at %.2f" % pace.scale)

func test_a_busy_processor_costs_no_sharpness() -> void:
	_play(30.0, 3.0, 2.0, 22.0)
	check(changes == 0, "it changed %d times" % changes)

func test_a_chip_that_does_not_tell() -> void:
	check(_play(30.0, 6.0, 7.0, 5.0, false) == 0.0, "still late at scale %.2f" % pace.scale)

func test_room_to_spare_makes_it_sharper() -> void:
	_play(200.0, 2.0, 1.0)
	check(is_equal_approx(pace.scale, 0.8), "it ended at %.2f" % pace.scale)

func test_it_does_not_hunt() -> void:
	# An easy room, then a hard one, over and over: it learns what the hard one can bear and stays there.
	var each: Array[int] = []
	for i: int in 9:
		changes = 0
		_play(60.0, 2.0, 2.2)
		_play(20.0, 9.0, 6.0)
		each.append(changes)
	check(each.slice(5).max() == 0, "it changed %s times" % str(each))

func test_a_hitch_changes_nothing() -> void:
	for i: int in 10:
		_play(5.0, 3.0, 3.0)
		pace.feed(0.3, 0.008)
	check(changes == 0, "it changed %d times" % changes)

func test_other_presets_are_left_alone() -> void:
	Settings.set_preset(Settings.Preset.PERFORMANCE)
	check(Settings.scale_limit == 1.0, "Performance is held to %.2f" % Settings.scale_limit)
	pace.free()
	pace = null
