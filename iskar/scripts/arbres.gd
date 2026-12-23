class_name Arbres
## Épicéas et feuillus : maillages à rameaux découpés, imposteurs au loin, tapis d'herbe autour de la caméra.
const LIMITE := 120.0
static var _m := {}
static var _mt: ShaderMaterial
static var _mi: ShaderMaterial
static func matiere() -> ShaderMaterial:
	if _mt == null: _mt = ShaderMaterial.new(); _mt.shader = load("res://shaders/arbre.gdshader"); _mt.set_shader_parameter("feuilles", load("res://tex/feuillage.png")); _mt.set_shader_parameter("matieres", load("res://tex/matieres.webp")); _mt.set_shader_parameter("limite", LIMITE)
	return _mt
class M:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var u2 := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	func p(a: Vector3, no: Vector3, uv: Vector2, k: Color, uv2 := Vector2.ZERO) -> void: v.append(a); n.append(no.normalized()); u.append(uv); c.append(k); u2.append(uv2)
	func tube(a: Vector3, b: Vector3, ra: float, rb: float, s := 7, v0 := 0.0) -> void:
		var d := (b - a).normalized(); var x := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.BACK).normalized(); var y := d.cross(x); var o := v.size(); var l := a.distance_to(b)
		for i in s + 1: var an := TAU * i / s; var r := x * cos(an) + y * sin(an); var t := float(i) / s * maxf(1.0, roundf(ra * TAU / 1.3)); p(a + r * ra, r, Vector2.ZERO, Color(1, a.y * 0.03, 0.7), Vector2(t, -v0 / 1.6)); p(b + r * rb, r, Vector2.ZERO, Color(1, b.y * 0.03, 0.85), Vector2(t, -(v0 + l) / 1.6))
		for i in s: var q := o + i * 2; ix.append_array([q, q + 1, q + 2, q + 2, q + 1, q + 3])
	func fin() -> ArrayMesh:
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_TEX_UV2] = u2; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
static func champs(m: ShaderMaterial) -> void: m.set_shader_parameter("champs_n", load("res://tex/champs.png")); m.set_shader_parameter("champs_l", load("res://tex/champs.png"))
## Haies : buissons vrais à moins de 72 m, silhouettes au-delà. l : [Transform3D, teinte]
static func haies(parent: Node3D, l: Array) -> void:
	var b := []; for e in 2: b.append(_buisson(e))
	var ma: ShaderMaterial = matiere().duplicate(); ma.set_shader_parameter("limite", 72.0); var pres := {}; var loin := {}; var i := 0
	for q in l: var o: Vector3 = q[0].origin; var c: Color = q[1]; c.a = 3.0 / 8.0; pres.get_or_add(Vector3i(int(floor(o.x / 56)), int(floor(o.z / 56)), i % 2), []).append([q[0], 3, c]); var s: float = q[0].basis.x.length() * 0.31; loin.get_or_add(Vector2i(int(floor(o.x / 300)), int(floor(o.z / 300))), []).append([Transform3D(Basis.from_scale(Vector3(s * 1.15, s, s * 1.15)), o - Vector3.UP * s * 2.6), 3 + i % 2, q[1]]); i += 1
	for k in pres: var m := _foule(pres[k], b[k.z], ma); m.visibility_range_end = 72.0 + 40.0; parent.add_child(m)
	var mi: ShaderMaterial = _mi.duplicate(); mi.set_shader_parameter("limite", 72.0)
	for k in loin: var m := _foule(loin[k], _carte, mi); m.visibility_range_end = 700; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; parent.add_child(m)
static var _carte: ArrayMesh
static func _buisson(e: int) -> ArrayMesh:
	var m := M.new(); var r := RandomNumberGenerator.new(); r.seed = 300 + e
	for i in 30:
		var s := Vector3(r.randfn(0, 1), absf(r.randfn(0, 1)) * 0.9 + 0.05, r.randfn(0, 1)).normalized(); var pt := s * Vector3(0.95, 1.45, 0.95) * pow(r.randf(), 0.25) * r.randf_range(0.8, 1.08) + Vector3.UP * 0.12
		var f := (s * 1.2 + Vector3(r.randfn(0, 1), r.randfn(0, 1), r.randfn(0, 1)) * 0.5).normalized(); var x := f.cross(Vector3.UP).normalized().rotated(f, r.randf() * TAU); var y := f.cross(x); var w := r.randf_range(0.50, 0.70); var o := m.v.size(); var oc := clampf(0.30 + pt.y * 0.42 + s.y * 0.15, 0.30, 1.0)
		for k in [[-1, -1], [1, -1], [-1, 1], [1, 1], [0, 0]]: var pp: Vector3 = pt + (x * k[0] + y * k[1]) * w - (Vector3.ZERO if k[0] == 0 else f * w * 0.35); m.p(pp, s + f * 0.35 + Vector3.UP * 0.2, Vector2(0.75 + k[0] * 0.246, 0.25 + k[1] * 0.246), Color(0, 0.06 + 0.05 * pp.y, oc))
		m.ix.append_array([o, o + 4, o + 1, o + 1, o + 4, o + 3, o + 3, o + 4, o + 2, o + 2, o + 4, o])
	return m.fin()
static func mesh(e: int) -> ArrayMesh:
	if not _m.has(e): _m[e] = _epicea(e) if e < 3 else _feuillu(e)
	return _m[e]
static func _epicea(e: int) -> ArrayMesh:
	var m := M.new(); var r := RandomNumberGenerator.new(); r.seed = 40 + e; var H: float = [14.0, 12.5, 15.2][e]; var W: float = [3.1, 3.3, 2.6][e]; m.tube(Vector3(0, -0.6, 0), Vector3(0.05, H * 0.5, 0), 0.24, 0.13); m.tube(Vector3(0.05, H * 0.5, 0), Vector3(0, H * 0.97, 0), 0.13, 0.02, 5, H * 0.5)
	var y := H * 0.07; var an := 0.0; var g := 0
	while y < H * 0.975: # rameaux en spirale, de longueurs inégales, aux côtés retombants
		var t := y / H; var L := W * pow(1.0 - t, 0.80) * (0.62 + 0.38 * smoothstep(0.03, 0.20, t)) + 0.30; an += 2.39996 + r.randf_range(-0.3, 0.3); g += 1
		var l := L * r.randf_range(0.70, 1.14); var d := Vector3(cos(an), 0, sin(an)); var la := Vector3(-sin(an), 0, cos(an)); var mo := lerpf(-0.42, 0.70, pow(t, 1.5)) + r.randf_range(-0.10, 0.10); var w := l * r.randf_range(0.34, 0.44) + 0.14; var vy := 0.0 if g % 2 else 0.5; var pend := lerpf(1.05, 0.55, t); var ro := r.randf_range(-0.22, 0.22); var o := m.v.size()
		for k in 3:
			var q := k / 2.0; var c0 := Vector3(0, y, 0) + d * l * q + Vector3.UP * l * (mo * q + (0.26 if t < 0.7 else 0.05) * q * q)
			for s in [-1, 0, 1]: var pt: Vector3 = c0 + la * s * w * (1.0 - 0.22 * pend) + Vector3.UP * (-absf(s) * w * pend * 0.72 + s * w * ro); m.p(pt, d * 0.9 + la * s * 0.5 + Vector3.UP * 0.6, Vector2((512.0 + s * 372.0) / 2048.0, vy + (1008.0 - q * 1000.0) / 2048.0), Color(0, 0.04 + t * 0.25 + q * 0.18, lerpf(0.22, 1.0, pow(q, 0.75)) * lerpf(0.70, 1.0, t) * (1.0 if s == 0 else 0.82)))
		for k in 2: for s in 2: var b := o + k * 3 + s; m.ix.append_array([b, b + 3, b + 1, b + 1, b + 3, b + 4])
		y += lerpf(0.105, 0.115, t) * H / 14.0 * (1.0 if t < 0.8 else 0.9)
	for i in 2: var a2 := i * PI / 2; var la := Vector3(cos(a2), 0, sin(a2)); var o := m.v.size(); m.p(Vector3(0, H * 0.87, 0) - la * 0.42, Vector3.UP, Vector2(0.07, 0.49), Color(0, 0.3, 0.8)); m.p(Vector3(0, H * 0.87, 0) + la * 0.42, Vector3.UP, Vector2(0.43, 0.49), Color(0, 0.3, 0.8)); m.p(Vector3(0, H * 1.03, 0) - la * 0.25, Vector3.UP, Vector2(0.12, 0.01), Color(0, 0.3, 1)); m.p(Vector3(0, H * 1.03, 0) + la * 0.25, Vector3.UP, Vector2(0.38, 0.01), Color(0, 0.3, 1)); m.ix.append_array([o, o + 2, o + 1, o + 1, o + 2, o + 3])
	return m.fin()
static func _feuillu(e: int) -> ArrayMesh:
	var m := M.new(); var r := RandomNumberGenerator.new(); r.seed = 91 + e * 7; var c := Vector3(0, 6.6, 0); var bl := [[Vector3(0, 8.6, 0), 2.1]]; m.tube(Vector3(0, -0.6, 0), Vector3(0.1, 2.5, 0.05), 0.29, 0.20, 8); m.tube(Vector3(0.1, 2.5, 0.05), Vector3(-0.1, 6.6, 0.1), 0.20, 0.07, 6, 3.0)
	for i in 9:
		var an := i * 2.4 + r.randf() * 0.5; var h := 2.3 + i * 0.36; var ra := r.randf_range(2.0, 3.3) * (1.0 if i < 6 else 0.75); var f := Vector3(cos(an) * ra, h + r.randf_range(1.6, 2.8), sin(an) * ra); var g := Vector3(0, h, 0).lerp(f, 0.5) + Vector3.UP * 0.35; m.tube(Vector3(0, h, 0), g, 0.10, 0.06, 5); m.tube(g, f, 0.06, 0.015, 5, 1.6); bl.append([f, r.randf_range(1.35, 1.95)])
	for i in 104: # chaque branche porte sa masse de feuillage : la couronne reste bosselée
		var q: Array = bl[i % bl.size()]; var s := Vector3(r.randfn(0, 1), r.randfn(0, 1) + 0.25, r.randfn(0, 1)).normalized(); var pt: Vector3 = q[0] + s * Vector3(1.0, 0.72, 1.0) * q[1] * pow(r.randf(), 0.30); var no: Vector3 = (pt - q[0]).normalized() * 0.7 + (pt - c).normalized() * 0.6
		var f := (no + Vector3(r.randfn(0, 1), r.randfn(0, 1), r.randfn(0, 1)) * 0.55).normalized(); var x := f.cross(Vector3.UP).normalized().rotated(f, r.randf() * TAU); var y := f.cross(x); var w := r.randf_range(0.80, 1.20); var o := m.v.size(); var oc := clampf(0.30 + (pt - c).length() / 5.2 + s.y * 0.22, 0.28, 1.0)
		for k in [[-1, -1], [1, -1], [-1, 1], [1, 1], [0, 0]]: var pp: Vector3 = pt + (x * k[0] + y * k[1]) * w - (Vector3.ZERO if k[0] == 0 else f * w * 0.35); m.p(pp, (pp - q[0]).normalized() * 0.6 + (pp - c).normalized() * 0.6 + f * 0.3, Vector2(0.75 + k[0] * 0.246, 0.25 + k[1] * 0.246), Color(0, 0.10 + 0.25 * (pp.y / 10.0), oc))
		m.ix.append_array([o, o + 4, o + 1, o + 1, o + 4, o + 3, o + 3, o + 4, o + 2, o + 2, o + 4, o])
	return m.fin()
## l : [Transform3D, espèce, teinte]. Un maillage vrai près de la caméra, un imposteur au-delà.
static func planter(parent: Node3D, l: Array, ombre := true) -> void:
	var pres := {}; var loin := {}
	for q in l: var o: Vector3 = q[0].origin; pres.get_or_add(Vector3i(int(floor(o.x / 64)), int(floor(o.z / 64)), q[1]), []).append(q); loin.get_or_add(Vector2i(int(floor(o.x / 340)), int(floor(o.z / 340))), []).append(q)
	for k in pres: var i := _foule(pres[k], mesh(k.z), matiere()); i.visibility_range_end = LIMITE + 50; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombre else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; parent.add_child(i)
	if _mi == null: _mi = ShaderMaterial.new(); _mi.shader = load("res://shaders/imposteur.gdshader"); _mi.set_shader_parameter("limite", LIMITE); if ResourceLoader.exists("res://tex/imposteurs.png"): _mi.set_shader_parameter("planche", load("res://tex/imposteurs.png"))
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(-0.5, 1, 0), Vector3(0.5, 1, 0)]); a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]); a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 0)]); a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 1, 2, 3]); var c := ArrayMesh.new(); c.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); c.custom_aabb = AABB(Vector3(-8, 0, -8), Vector3(16, 17, 16)); _carte = c
	for k in loin: var i := _foule(loin[k], c, _mi); i.visibility_range_end = 1500; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; parent.add_child(i)
static func _foule(l: Array, me: Mesh, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true; mm.mesh = me; mm.instance_count = l.size() # sans couleurs d'instance, celles du maillage arrivent à zéro
	for i in l.size(): mm.set_instance_color(i, Color.WHITE); mm.set_instance_transform(i, l[i][0]); var c: Color = l[i][2]; c.a = l[i][1] / 8.0; mm.set_instance_custom_data(i, c)
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = mat; return o
static func herbe(relief: Texture2D, n := 5000) -> MultiMeshInstance3D:
	var m := M.new(); for i in 2: var an := i * PI / 2 + 0.3; var x := Vector3(cos(an), 0, sin(an)) * 0.42; var o := m.v.size(); m.p(-x, Vector3.UP, Vector2(0, 1), Color.WHITE); m.p(x, Vector3.UP, Vector2(1, 1), Color.WHITE); m.p(-x + Vector3.UP, Vector3.UP, Vector2(0, 0), Color.WHITE); m.p(x + Vector3.UP, Vector3.UP, Vector2(1, 0), Color.WHITE); m.ix.append_array([o, o + 2, o + 1, o + 1, o + 2, o + 3])
	var r := RandomNumberGenerator.new(); r.seed = 4; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = m.fin(); mm.instance_count = n
	for i in n: mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(0.74, 0.66, 0.74) * r.randf_range(0.5, 1.0)), Vector3(r.randf() * 60, 0, r.randf() * 60))); mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/herbe.gdshader"); mt.set_shader_parameter("relief", relief); mt.set_shader_parameter("biomes", load("res://tex/biomes.png")); champs(mt); mt.set_shader_parameter("feuilles", load("res://tex/feuillage.png")); mt.set_shader_parameter("bruit", load("res://tex/clouds.png"))
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = mt; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.custom_aabb = AABB(Vector3(-3000, -200, -3000), Vector3(6000, 800, 6000)); return o
## Brins près de la caméra : touffes de neuf lames courbes.
static func brins(relief: Texture2D, n := 6400) -> MultiMeshInstance3D:
	var m := M.new(); var r := RandomNumberGenerator.new(); r.seed = 11
	for i in 9:
		var an := r.randf() * TAU; var d := Vector3(cos(an), 0, sin(an)); var H := r.randf_range(0.13, 0.36); var co := r.randf_range(0.15, 0.75) * H; var k := Color(r.randf(), r.randf(), r.randf()); var o := m.v.size()
		for q in [[0.0, 0.0], [0.0, 1.0], [0.55, 0.0], [0.55, 1.0], [1.0, 0.5]]: var t: float = q[0]; m.p(d * co * t * t + Vector3.UP * H * (t - 0.16 * t * t * co / H), (d - Vector3.UP * 0.0), Vector2(q[1], t), k)
		m.ix.append_array([o, o + 2, o + 1, o + 1, o + 2, o + 3, o + 2, o + 4, o + 3])
	return _tapis("brins", m.fin(), relief, r, n, 19.0)
static func gazon(relief: Texture2D, n := 5200) -> MultiMeshInstance3D:
	var m := M.new(); var r := RandomNumberGenerator.new(); r.seed = 12
	for i in 3: var an := i * PI / 3; var x := Vector3(cos(an), 0, sin(an)) * 0.62; var no := Vector3(-sin(an), 0, cos(an)) * 0.16 * (i - 1); var o := m.v.size(); m.p(-x + no, Vector3.UP, Vector2(0, 1), Color.WHITE); m.p(x + no, Vector3.UP, Vector2(1, 1), Color.WHITE); m.p(-x + no + Vector3.UP * 0.46, Vector3.UP, Vector2(0, 0), Color.WHITE); m.p(x + no + Vector3.UP * 0.46, Vector3.UP, Vector2(1, 0), Color.WHITE); m.ix.append_array([o, o + 2, o + 1, o + 1, o + 2, o + 3])
	var g := _tapis("gazon", m.fin(), relief, r, n, 72.0); g.material_override.set_shader_parameter("gazon", load("res://tex/gazon.png")); return g
static func _tapis(sh: String, me: Mesh, relief: Texture2D, r: RandomNumberGenerator, n: int, cote: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true; mm.mesh = me; mm.instance_count = n
	for i in n: mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.75, 1.2)), Vector3(r.randf() * cote, 0, r.randf() * cote))); mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf())); mm.set_instance_color(i, Color.WHITE)
	var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/%s.gdshader" % sh); mt.set_shader_parameter("relief", relief); mt.set_shader_parameter("biomes", load("res://tex/biomes.png")); champs(mt); mt.set_shader_parameter("bruit", load("res://tex/clouds.png")); mt.set_shader_parameter("cote", cote)
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = mt; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.custom_aabb = AABB(Vector3(-3000, -200, -3000), Vector3(6000, 800, 6000)); return o
