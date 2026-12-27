class_name CushionShape
extends RefCounted
## Where the cloth of a dented seat really is. The same sums as shaders/soft.gdshaderinc, done on the processor for the tests.

const SEATED: int = 3

static func _past(p: Vector3, way: Vector3, from: Vector4, to: Vector4) -> float:
	var a: Vector3 = Vector3(from.x, from.y, from.z)
	var along: Vector3 = Vector3(to.x, to.y, to.z) - a
	var level: Vector3 = along - way * along.dot(way)
	var off: Vector3 = p - a
	var aside: Vector3 = off - way * off.dot(way)
	var h: float = clampf(aside.dot(level) / maxf(level.dot(level), 1e-6), 0.0, 1.0)
	var s: float = (aside - level * h).length() / from.w
	return (a + along * h - p).dot(way) + from.w * (1.0 - 0.5 * s * s if s < 1.0 else 1.5 - s)

static func _blend(a: float, b: float, k: float) -> float:
	var h: float = maxf(k - absf(a - b), 0.0) / k
	return maxf(a, b) + h * h * k * 0.25

static func _dent(p: Vector3, way: Vector3, press: Array[PackedVector4Array], deep: float, first: int, last: int) -> float:
	var most: float = -1.0
	for i: int in range(first, last):
		most = _blend(most, _past(p, way, press[0][i], press[1][i]), 0.035)
	var d: float = -_blend(-0.5 * (most + sqrt(most * most + 0.0004)), -deep, 0.02)
	return maxf(d, 0.0) * smoothstep(-0.10, -0.01, most) * (1.0 - smoothstep(deep + 0.05, deep + 0.09, most))

## How far one place on a cushion moves. n: the way it faces. press: as Cushions.press is given it.
static func pushed(p: Vector3, n: Vector3, press: Array[PackedVector4Array], back: Vector3, deep: float) -> Vector3:
	return Vector3.DOWN * _dent(p, Vector3.DOWN, press, deep, 0, SEATED) * smoothstep(0.0, 0.55, n.y) + back * _dent(p, back, press, deep, SEATED, 5) * smoothstep(0.0, 0.55, -n.dot(back))

## Every vertex of what is drawn round the seat she is in, before and after: {"was", "now", "faces"}.
static func of(all: Cushions) -> Dictionary:
	var was: PackedVector3Array = PackedVector3Array()
	var now: PackedVector3Array = PackedVector3Array()
	var faces: PackedVector3Array = PackedVector3Array()
	for piece: Cushions.Piece in all.pieces.values():
		var m: MeshInstance3D = piece.drawn
		var xf: Transform3D = m.global_transform
		for i: int in m.mesh.get_surface_count():
			var a: Array = m.mesh.surface_get_arrays(i)
			var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var f: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
			for v: int in at.size():
				var p: Vector3 = xf * at[v]
				if p.distance_to(Vector3(all.now_from[0].x, all.now_from[0].y, all.now_from[0].z)) > 0.9:
					continue
				var n: Vector3 = (xf.basis * Vector3(f[v * 3], f[v * 3 + 1], f[v * 3 + 2])).normalized()
				was.append(p)
				faces.append(n)
				now.append(p + pushed(p, n, [all.now_from, all.now_to], all.back, all.deep))
	return {"was": was, "now": now, "faces": faces}
