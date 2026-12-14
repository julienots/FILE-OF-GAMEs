extends MeshInstance3D
## Camera-following LOD ocean surface. One mesh made of nested square rings; each ring doubles
## the vertex spacing. Seam vertices carry their neighbour offset in UV2 so the shader can snap
## them onto the coarse edge (no cracks). The mesh is snapped to 2 * base spacing to avoid swimming.

var base_spacing := 0.75
var core_cells := 64 # cells across the finest square
var rings := 8
var follow: Node3D

func build(quality: int) -> void:
	match quality:
		0:
			base_spacing = 1.5; core_cells = 48; rings = 7
		1:
			base_spacing = 1.0; core_cells = 64; rings = 8
		_:
			base_spacing = 0.6; core_cells = 96; rings = 9
	mesh = _build_mesh()
	extra_cull_margin = 16.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The mesh is huge and always around the camera: never frustum cull it.
	custom_aabb = AABB(Vector3(-20000, -50, -20000), Vector3(40000, 100, 40000))

func _build_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var lookup := {}
	# Level 0: full square.
	var half0 := core_cells / 2
	_add_level(verts, uv2, idx, lookup, base_spacing, half0, 0, false)
	var s := base_spacing
	for l in range(1, rings):
		s *= 2.0
		# outer half extent in cells of this level = half0, inner hole = half0/2
		_add_level(verts, uv2, idx, lookup, s, half0, half0 / 2, true)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	norms.fill(Vector3.UP)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _key(x: float, z: float) -> Vector2i:
	return Vector2i(roundi(x * 100.0), roundi(z * 100.0))

func _vertex(verts: PackedVector3Array, uv2: PackedVector2Array, lookup: Dictionary, x: float, z: float, seam: Vector2) -> int:
	var k := _key(x, z)
	if lookup.has(k):
		var i: int = lookup[k]
		if seam != Vector2.ZERO:
			uv2[i] = seam
		return i
	verts.append(Vector3(x, 0.0, z))
	uv2.append(seam)
	lookup[k] = verts.size() - 1
	return verts.size() - 1

func _add_level(verts: PackedVector3Array, uv2: PackedVector2Array, idx: PackedInt32Array, lookup: Dictionary, s: float, half: int, hole: int, _ring: bool) -> void:
	for cz in range(-half, half):
		for cx in range(-half, half):
			if hole > 0 and cx >= -hole and cx < hole and cz >= -hole and cz < hole:
				continue
			var ids := []
			for c in [Vector2i(cx, cz), Vector2i(cx + 1, cz), Vector2i(cx + 1, cz + 1), Vector2i(cx, cz + 1)]:
				var seam := Vector2.ZERO
				# Outer boundary of this level meets the next coarser level: odd vertices are seams.
				var on_x_edge: bool = absi(c.x) == half
				var on_z_edge: bool = absi(c.y) == half
				if on_z_edge and not on_x_edge and (c.x % 2) != 0:
					seam = Vector2(s, 0.0)
				elif on_x_edge and not on_z_edge and (c.y % 2) != 0:
					seam = Vector2(0.0, s)
				ids.append(_vertex(verts, uv2, lookup, c.x * s, c.y * s, seam))
			# alternate diagonal for nicer shading
			if (cx + cz) % 2 == 0:
				idx.append_array([ids[0], ids[2], ids[1], ids[0], ids[3], ids[2]])
			else:
				idx.append_array([ids[0], ids[3], ids[1], ids[1], ids[3], ids[2]])

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var target: Vector3 = cam.global_position if cam else (follow.global_position if follow else Vector3.ZERO)
	var snap := base_spacing * 2.0
	global_position = Vector3(snappedf(target.x, snap), 0.0, snappedf(target.z, snap))
