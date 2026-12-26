class_name MotionBank
extends Resource
## Captured movement on her skeleton: looping strides at several speeds, and takes of standing about.
## Built by tools/pipeline/person/motion.py and tools/bake_motion.gd.

const FPS: float = 30.0

@export var bones: PackedStringArray = PackedStringArray()
## name -> {at, frames, cyclic, speed, stride, contact}
@export var clips: Dictionary = {}
@export var rotations: PackedFloat32Array = PackedFloat32Array()
@export var roots: PackedVector3Array = PackedVector3Array()

func seconds(clip: StringName) -> float:
	return float(clips[clip]["frames"]) / FPS

## Writes the pose at a frame into out, and returns where the pelvis is. Loops, or stops at the end.
func sample(clip: StringName, frame: float, out: Array[Quaternion]) -> Vector3:
	var c: Dictionary = clips[clip]
	var n: int = c["frames"]
	var a: int
	var b: int
	if c["cyclic"]:
		frame = fposmod(frame, n)
		a = int(frame) % n
		b = (a + 1) % n
	else:
		frame = clampf(frame, 0.0, n - 1.0)
		a = int(frame)
		b = mini(a + 1, n - 1)
	var t: float = frame - floorf(frame)
	var k: int = bones.size()
	var i: int = (int(c["at"]) + a) * k * 4
	var j: int = (int(c["at"]) + b) * k * 4
	for q: int in k:
		var x: Quaternion = Quaternion(rotations[i], rotations[i + 1], rotations[i + 2], rotations[i + 3])
		var y: Quaternion = Quaternion(rotations[j], rotations[j + 1], rotations[j + 2], rotations[j + 3])
		out[q] = blend(x, y, t)
		i += 4
		j += 4
	return roots[int(c["at"]) + a].lerp(roots[int(c["at"]) + b], t)

## A quick blend between nearby rotations.
static func blend(a: Quaternion, b: Quaternion, t: float) -> Quaternion:
	if a.dot(b) < 0.0:
		b = -b
	return (a * (1.0 - t) + b * t).normalized()
