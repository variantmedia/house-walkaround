class_name MeshParts
extends RefCounted
## Taking meshes apart, for the tools that join them.

## The coarsest of the plainer versions the importer has made of a surface that is never further off than this.
static func plainer(mesh: Mesh, i: int, near: float) -> PackedInt32Array:
	var index: PackedInt32Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX]
	for lod: Dictionary in RenderingServer.mesh_get_surface(mesh.get_rid(), i).get("lods", []):
		if float(lod["edge_length"]) > near:
			break
		var data: PackedByteArray = lod["index_data"]
		var wide: bool = mesh.surface_get_array_len(i) > 65535
		index = PackedInt32Array()
		@warning_ignore("integer_division")
		index.resize(data.size() / (4 if wide else 2))
		for k: int in index.size():
			index[k] = data.decode_u32(k * 4) if wide else data.decode_u16(k * 2)
	return index

## The same surface with fewer triangles, and only the points those use.
static func only_used(from: Array, index: PackedInt32Array) -> Array:
	var count: int = (from[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var to: Dictionary[int, int] = {}
	var fresh: PackedInt32Array = PackedInt32Array()
	for v: int in index:
		if not to.has(v):
			to[v] = to.size()
		fresh.append(to[v])
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	for kind: int in Mesh.ARRAY_INDEX:
		if from[kind] == null:
			continue
		var each: int = from[kind].size() / count
		var some: Variant = from[kind].slice(0, 0)
		for v: int in to:
			some.append_array(from[kind].slice(v * each, (v + 1) * each))
		out[kind] = some
	out[Mesh.ARRAY_INDEX] = fresh
	return out

## Moves a surface to where a thing stands.
static func move(a: Array, at: Transform3D) -> void:
	if at.is_equal_approx(Transform3D.IDENTITY):
		return
	a[Mesh.ARRAY_VERTEX] = at * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var turned: bool = at.basis.determinant() < 0.0
	if a[Mesh.ARRAY_NORMAL] != null:
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var upright: Basis = at.basis.inverse().transposed()
		for i: int in normals.size():
			normals[i] = (upright * normals[i]).normalized()
		a[Mesh.ARRAY_NORMAL] = normals
	if a[Mesh.ARRAY_TANGENT] != null:
		var tangents: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
		for i: int in range(0, tangents.size(), 4):
			var t: Vector3 = (at.basis * Vector3(tangents[i], tangents[i + 1], tangents[i + 2])).normalized()
			tangents[i] = t.x
			tangents[i + 1] = t.y
			tangents[i + 2] = t.z
			tangents[i + 3] *= -1.0 if turned else 1.0
		a[Mesh.ARRAY_TANGENT] = tangents
	if turned:
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for k: int in range(0, index.size(), 3):
			var second: int = index[k + 1]
			index[k + 1] = index[k + 2]
			index[k + 2] = second
		a[Mesh.ARRAY_INDEX] = index
