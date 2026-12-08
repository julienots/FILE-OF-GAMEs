extends RefCounted
## Kit de construction du quartier.
## - Géométrie : boîtes, prismes et cylindres en couleurs de sommet, fusionnés par cellule de 32 m
##   (peu d'appels de dessin, découpage par champ de vision conservé).
## - Collisions : une boîte par élément, sur les couches voulues, avec le type de surface pour les pas.
const Tuning = preload("res://ciel/core/tuning.gd")

const CELL := 32.0
const SOLID := Tuning.LAYER_WORLD | Tuning.LAYER_OCCLUDER   # mur : on s'y cogne et il masque

var root: Node3D
var _cells := {}          # Vector2i -> SurfaceTool
var _bodies := {}         # "layer:surface" -> StaticBody3D
var material: StandardMaterial3D
var low := false

func _init(parent: Node3D) -> void:
	root = parent
	material = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.92
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

func _st(p: Vector3) -> SurfaceTool:
	var key := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	if not _cells.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_cells[key] = st
	return _cells[key]

## Boîte pleine. `rot` = rotation autour de Y (radians). `layer` 0 = pas de collision.
func box(center: Vector3, size: Vector3, color: Color, layer := SOLID, surface := "pierre", rot := 0.0) -> void:
	_box_mesh(center, size, color, rot)
	if layer != 0:
		col_box(center, size, layer, surface, rot)

func _box_mesh(center: Vector3, size: Vector3, color: Color, rot := 0.0, shade := true) -> void:
	var st := _st(center)
	var b := Basis(Vector3.UP, rot)
	var h := size * 0.5
	# faces : normale, axes u et v
	var faces := [
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD],
		[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP]]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var c := n * h
		var uu := u * h
		var vv := v * h
		var corners := [c - uu - vv, c + uu - vv, c + uu + vv, c - uu + vv]
		var cols := []
		for k in corners:
			var col := color
			if shade:
				# fausse occlusion : le bas des murs un peu plus sombre, le dessus un peu plus clair
				var t: float = clampf((k.y + h.y) / maxf(size.y, 0.01), 0.0, 1.0)
				col = color.darkened(0.16 * (1.0 - t)) if absf(n.y) < 0.5 else (color.lightened(0.05) if n.y > 0 else color.darkened(0.3))
			cols.append(col)
		var idx := [0, 1, 2, 0, 2, 3]
		for i in idx:
			st.set_color(cols[i])
			st.set_normal(b * n)
			st.add_vertex(center + b * corners[i])

## Boîte visible seulement (pas de collision).
func deco(center: Vector3, size: Vector3, color: Color, rot := 0.0) -> void:
	_box_mesh(center, size, color, rot)

## Prisme triangulaire (toit à deux pans) le long de X, faîte en haut.
func roof(center: Vector3, size: Vector3, color: Color, rot := 0.0) -> void:
	var st := _st(center)
	var b := Basis(Vector3.UP, rot)
	var h := size * 0.5
	var a1 := Vector3(-h.x, -h.y, -h.z)
	var a2 := Vector3(h.x, -h.y, -h.z)
	var b1 := Vector3(-h.x, -h.y, h.z)
	var b2 := Vector3(h.x, -h.y, h.z)
	var t1 := Vector3(-h.x, h.y, 0)
	var t2 := Vector3(h.x, h.y, 0)
	var tris := [[a1, t1, t2], [a1, t2, a2], [b1, b2, t2], [b1, t2, t1], [a1, b1, t1], [a2, t2, b2], [a1, a2, b2], [a1, b2, b1]]
	for t in tris:
		var n: Vector3 = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
		for v in t:
			st.set_color(color if n.y > 0.1 else color.darkened(0.25))
			st.set_normal(b * n)
			st.add_vertex(center + b * v)

## Cylindre vertical (poteau, tronc, caméra).
func cyl(base: Vector3, radius: float, height: float, color: Color, sides := 8, layer := 0, surface := "metal") -> void:
	var st := _st(base)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := Vector3(cos(a0), 0, sin(a0)) * radius
		var p1 := Vector3(cos(a1), 0, sin(a1)) * radius
		var n := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
		for v in [p0, p1 + Vector3.UP * height, p1, p0, p0 + Vector3.UP * height, p1 + Vector3.UP * height]:
			st.set_color(color.darkened(0.15 * (1.0 - v.y / height)))
			st.set_normal(n)
			st.add_vertex(base + v)
		for v in [Vector3.UP * height, p1 + Vector3.UP * height, p0 + Vector3.UP * height]:
			st.set_color(color.lightened(0.05))
			st.set_normal(Vector3.UP)
			st.add_vertex(base + v)
	if layer != 0:
		col_box(base + Vector3.UP * height * 0.5, Vector3(radius * 1.6, height, radius * 1.6), layer, surface)

## Sphère basse définition (feuillage, lampadaire).
func blob(center: Vector3, radius: Vector3, color: Color) -> void:
	var st := _st(center)
	var rings := 4
	var seg := 7
	for r in rings:
		var t0 := PI * r / rings
		var t1 := PI * (r + 1) / rings
		for s in seg:
			var p0 := TAU * s / seg
			var p1 := TAU * (s + 1) / seg
			var v := [_sph(t0, p0), _sph(t1, p0), _sph(t1, p1), _sph(t0, p0), _sph(t1, p1), _sph(t0, p1)]
			for q in v:
				st.set_color(color.darkened(0.25 * (1.0 - (q.y + 1.0) * 0.5)))
				st.set_normal(q)
				st.add_vertex(center + q * radius)

func _sph(theta: float, phi: float) -> Vector3:
	return Vector3(sin(theta) * cos(phi), cos(theta), sin(theta) * sin(phi))

## Collision seule.
func col_box(center: Vector3, size: Vector3, layer := SOLID, surface := "pierre", rot := 0.0) -> CollisionShape3D:
	var key := "%d:%s" % [layer, surface]
	if not _bodies.has(key):
		var body := StaticBody3D.new()
		body.name = "Col_%d_%s" % [layer, surface]
		body.collision_layer = layer
		body.collision_mask = 0
		body.set_meta("surface", surface)
		root.add_child(body)
		_bodies[key] = body
	var s := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	s.shape = sh
	s.position = center
	s.rotation.y = rot
	_bodies[key].add_child(s)
	return s

## Rampe (escalier simplifié) : boîte inclinée autour de l'axe local X après rotation Y.
func ramp(center: Vector3, size: Vector3, slope: float, color: Color, rot := 0.0, surface := "metal") -> void:
	var st := _st(center)
	var b := Basis(Vector3.UP, rot) * Basis(Vector3.RIGHT, slope)
	var h := size * 0.5
	# marches visibles
	var steps := maxi(2, int(size.z / 0.3))
	for i in steps:
		var z := -h.z + (i + 0.5) * size.z / steps
		var sc := center + b * Vector3(0, 0, z)
		_box_mesh(sc + Vector3(0, -0.06, 0), Vector3(size.x, 0.12, size.z / steps * 1.02), color.darkened(0.05 * (i % 2)), rot)
	var key := "%d:%s" % [Tuning.LAYER_WORLD, surface]
	var s := col_box(center, size, Tuning.LAYER_WORLD, surface)
	s.basis = b
	s.position = center

func flush() -> void:
	for key in _cells:
		var st: SurfaceTool = _cells[key]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = material
		mi.name = "Cell_%d_%d" % [key.x, key.y]
		root.add_child(mi)
	_cells.clear()

## Matériau simple (verre, lumière, ciel…) pour un MeshInstance à part.
static func mat(color: Color, unshaded := false, alpha := 1.0, emission := Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if emission != Color.BLACK:
		m.emission_enabled = true
		m.emission = emission
	return m
