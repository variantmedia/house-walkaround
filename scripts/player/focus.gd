class_name Focus
extends RefCounted
## What is sharp in the picture. Her eyes always are; what lies well behind them softens a little when she sits or
## stands about indoors and the view has been left alone, and clears the moment you look round, so that it is never in
## the way of finding anything. Out of doors and on the move everything is sharp. The fireside close-up softens more.
##
## The setting is "focus" in Settings.graphics. It is a matter of looks: blurring costs time, it never saves any.

## How soft: sitting, standing, and in the close-up.
const SEATED: float = 0.040
const STANDING: float = 0.022
const CLOSE_UP: float = 0.10
## Metres behind her eyes that stay sharp, and over how many more it softens: in the usual view, and in the close-up.
const SHARP: Vector2 = Vector2(0.90, 0.30)
const SOFTENS: Vector2 = Vector2(3.2, 1.1)
## Seconds with nothing touched before it begins.
const WAIT: float = 2.5
## How fast it comes and how fast it goes, a second.
const COMES: float = 0.9
const GOES: float = 5.0

## How soft the background is now, in the usual view.
var soft: float = 0.0
## How far in front of the camera her eyes are.
var depth: float = 2.0

var _lens: CameraAttributesPractical

func _init(lens: CameraAttributesPractical) -> void:
	_lens = lens

## portrait: 0 the usual view, 1 the close-up.
func update(camera: Camera3D, her: Person, portrait: float, delta: float) -> void:
	if her == null or not bool(Settings.graphics.get("focus", false)):
		soft = 0.0
		_lens.dof_blur_far_enabled = false
		return
	var there: float = (her.eyes() - camera.global_position).dot(-camera.global_basis.z)
	var want: float = _wanted(her) if there > 0.4 else 0.0
	soft = lerpf(soft, want, 1.0 - exp(-(COMES if want > soft else GOES) * delta))
	# A cut to somewhere else is followed at once; anything else smoothly.
	depth = there if absf(there - depth) > 2.0 else lerpf(depth, there, 1.0 - exp(-10.0 * delta))
	var amount: float = lerpf(soft, CLOSE_UP, portrait)
	_lens.dof_blur_far_enabled = amount > 0.002
	_lens.dof_blur_far_distance = maxf(depth, 0.1) + lerpf(SHARP.x, SHARP.y, portrait)
	_lens.dof_blur_far_transition = lerpf(SOFTENS.x, SOFTENS.y, portrait)
	_lens.dof_blur_amount = amount

func _wanted(her: Person) -> float:
	if InputRouter.quiet < WAIT or her.ghost > 0.1 or not her.is_indoors(her.position_now()):
		return 0.0
	if her.is_sat():
		return SEATED
	return STANDING if her.mode == Person.Mode.GROUND and her.gait.moving < 0.1 else 0.0
