extends RefCounted
## Petit constructeur de maillages en segments facettés (Claude Inter), pour le géant et les chasseurs.
## Même principe que models.gd : des « os » coniques à facettes plates, couleur par sommet.

static var _mat: StandardMaterial3D
static var _glow := {}

static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.roughness = 0.82
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat

static func glow(col: Color, energy := 3.0) -> StandardMaterial3D:
	var key := col.to_html() + str(energy)
	if not _glow.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = energy
		_glow[key] = m
	return _glow[key]

static func rod(st: SurfaceTool, a: Vector3, b: Vector3, r: float, t: float, col: Color, n := 7, flat := 1.0) -> void:
	var arm := (b - a).normalized()
	if arm.length() < 0.001:
		return
	var u := arm.cross(Vector3.FORWARD if absf(arm.z) < 0.92 else Vector3.UP).normalized()
	var v := arm.cross(u) * flat
	for j in n:
		var h := TAU * j / n
		var l := TAU * (j + 1) / n
		var d := u * cos(h) + v * sin(h)
		var e := u * cos(l) + v * sin(l)
		st.set_color(col.darkened(0.05 * (j % 3)))
		_tri(st, a + r * d, a + r * e, b + t * e)
		_tri(st, a + r * d, b + t * e, b + t * d)
		_tri(st, a, a + r * e, a + r * d)
		_tri(st, b, b + t * d, b + t * e)

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		return
	st.set_normal(n.normalized())
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)

static func part(parent: Node3D, st: SurfaceTool, pos := Vector3.ZERO, mat: Material = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = mat if mat else material()
	m.position = pos
	parent.add_child(m)
	return m
