extends Node3D
## Arbres, haies, forêt : trois étages (rameaux entiers, rameaux larges, image). L'oeil choisit à chaque pas ; un appel de dessin par espèce et par étage.
const CASE := 32.0
const TRONC := [.15, .36, .27, .24, .28, .50]
const COURONNE := [[2.9, 2.0], [7.3, 4.3], [8.8, 4.0], [9.5, 2.6], [6.5, 2.6], [1.0, 1.4]]
const POMMES := 34
var seuils := Vector4(11, 14, 44, 52)
var boules := PackedVector4Array()          # couronnes proches : ombre portée sur l'herbe
var mats: Array[ShaderMaterial] = []
var _a: Array = []
var _h := PackedFloat32Array()
var _cases := {}
var _mm := []                               # [espèce][étage]
var _ombre := []
var _corps: Array[CollisionShape3D] = []
var _oeil := Vector3(1e9, 0, 0)
var _vise := Vector3.ZERO
var _champ := 0.0
var _pose := Vector3(1e9, 0, 0)
var _nb_ombres := 6
var _plafond := 34000                       # triangles des arbres proches ; au coeur de la forêt les étages se resserrent
var _serre := 1.0
var _base := Vector4(12, 15, 42, 50)
var tris := 0
var _n_tri := []

static func cadre(m: Mesh) -> Vector2:
	## Largeur et hauteur de l'image lointaine d'une espèce.
	var b := m.get_aabb(); var h := maxf(b.end.y * 1.04, maxf(maxf(b.end.x, -b.position.x), maxf(b.end.z, -b.position.z)) * 2.04 / (340.0 / 384.0)); return Vector2(h * 340.0 / 384.0, h)

func batit(sol: Node3D) -> void:
	var d: Dictionary = (load("res://matieres/arbres.json") as JSON).data; _a = d["a"]
	var ma := {}; var sc: Node = (load("res://matieres/arbres.glb") as PackedScene).instantiate()
	for n: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false): ma[String(n.name)] = n.mesh
	sc.free()
	var m := ShaderMaterial.new(); m.shader = preload("res://monde/arbre.gdshader"); m.set_shader_parameter("feuillage", load("res://matieres/feuillage.png")); m.set_shader_parameter("col", load("res://matieres/bati_col.jpg")); m.set_shader_parameter("rel", load("res://matieres/bati_nor.webp"))
	var ml := ShaderMaterial.new(); ml.shader = preload("res://monde/arbre_loin.gdshader"); ml.set_shader_parameter("image", load("res://matieres/arbres_loin.png")); mats = [m, ml]
	var ca := []
	for e: String in d["especes"]:
		var l := []; var t := []
		for k in [["pres", 40], ["milieu", 260]]: l.append(_multi("%s_%s" % [e, k[0]], ma["%s_%s" % [e, k[0]]], m, k[1])); t.append((ma["%s_%s" % [e, k[0]]] as ArrayMesh).surface_get_array_index_len(0) / 3)
		_mm.append(l); _n_tri.append(t); ca.append(cadre(ma[e + "_pres"])); var o := _multi(e + "_ombre", ma[e + "_milieu"], m, 14); _ombre.append(o)
		var mi: MultiMeshInstance3D = get_node(e + "_ombre"); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	# Panneaux lointains : tous dans un seul tampon
	var q := []; q.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var ix := PackedInt32Array()
	for j in 2:
		for i in 2: v.append(Vector3(i - .5, j, 0))
	ix.append_array([0, 1, 2, 1, 3, 2])
	q[Mesh.ARRAY_VERTEX] = v; q[Mesh.ARRAY_INDEX] = ix; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q)
	var lots := {}; _h.resize(_a.size())      # par pièces de 200 m, puis par secteurs au-delà : le moteur écarte ce qui est derrière
	for i in _a.size():
		var a: Array = _a[i]; _h[i] = sol.hauteur(a[0], a[1]) - .05; var c := Vector2i(floori(a[0] / CASE), floori(a[1] / CASE)); var w: Vector2 = ca[int(a[2])] * float(a[3])
		if absf(a[0]) < 460 and absf(a[1]) < 460:
			if not _cases.has(c): _cases[c] = PackedInt32Array()
			_cases[c].append(i)
		var lot := Vector2i(floori((a[0] + 500.0) / 200.0), floori((a[1] + 500.0) / 200.0)) if absf(a[0]) < 500 and absf(a[1]) < 500 else Vector2i(100 + int((atan2(a[1], a[0]) + PI) / TAU * 11.99), 0)
		if not lots.has(lot): lots[lot] = [PackedFloat32Array(), AABB(Vector3(a[0], _h[i], a[1]), Vector3.ZERO)]
		var lt: PackedFloat32Array = lots[lot][0]; lt.append_array([1, 0, 0, a[0], 0, 1, 0, _h[i], 0, 0, 1, a[1], 1, 1, 1, 1, fposmod(float(a[4]) * .77, 1.0), a[2], w.x, w.y]); lots[lot][0] = lt; lots[lot][1] = (lots[lot][1] as AABB).merge(AABB(Vector3(a[0] - w.x * .5, _h[i], a[1] - w.x * .5), Vector3(w.x, w.y, w.x)))
	for lot: Vector2i in lots:
		var t: PackedFloat32Array = lots[lot][0]; var no := "loin_%d_%d" % [lot.x, lot.y]; var mm := _multi(no, am, ml, t.size() / 20); mm.buffer = t; mm.visible_instance_count = -1; get_node(no).custom_aabb = lots[lot][1]
	# Pommes tombées
	var po := _multi("pommes", ma["pomme"], m, POMMES); po.visible_instance_count = POMMES; var r := RandomNumberGenerator.new(); r.seed = 3; get_node("pommes").visibility_range_end = 26.0
	get_node("pommes").custom_aabb = AABB(Vector3(-11.5, -1, 2.5), Vector3(6, 2, 6))
	for i in POMMES:
		var an := r.randf() * TAU; var ra := .5 + 2.2 * sqrt(r.randf()); var x := -8.5 + ra * cos(an); var z := 5.5 + ra * sin(an)
		po.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(r.randf_range(-1.2, 1.2), an * 3, r.randf_range(-1, 1))).scaled(Vector3.ONE * r.randf_range(.8, 1.1)), Vector3(x, sol.hauteur(x, z) + .003, z))); po.set_instance_custom_data(i, Color(r.randf(), 2, 0)); po.set_instance_color(i, Color.WHITE)
	var s := StaticBody3D.new(); s.name = "Troncs"; s.collision_layer = 1; s.collision_mask = 0; add_child(s)
	for i in 30: var f := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.height = 4.0; cy.radius = .2; f.shape = cy; f.position = Vector3(0, -80, i * 3); s.add_child(f); _corps.append(f)
	boules.resize(8)

func _multi(n: String, me: Mesh, m: Material, nb: int) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = me; mm.instance_count = nb; mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.name = n; mi.multimesh = mm; mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-2000, -100, -2000), Vector3(4000, 500, 4000)); add_child(mi); return mm

func qualite(n: int) -> void:
	_base = [Vector4(6, 8, 22, 28), Vector4(9, 12, 32, 38), Vector4(12, 15, 42, 50), Vector4(20, 24, 60, 70)][n]; _nb_ombres = [2, 4, 6, 14][n]; _plafond = [13000, 22000, 30000, 60000][n]; _regle(1.0)
	_oeil = Vector3(1e9, 0, 0); _pose = _oeil

func _regle(k: float) -> void:
	_serre = k; seuils = _base * k
	for m in mats: m.set_shader_parameter("seuils", seuils)

static func _ecrit(t: PackedFloat32Array, a: Array, h: float, etage: float) -> void:
	var c := cos(float(a[4])) * float(a[3]); var s := sin(float(a[4])) * float(a[3])
	t.append_array([c, 0, s, a[0], 0, a[3], 0, h, -s, 0, c, a[1], 1, 1, 1, 1, fposmod(float(a[4]) * .77, 1.0), etage, 0, 0])

static func _remplit(mm: MultiMesh, t: PackedFloat32Array, n: Node3D) -> int:
	var nb := mini(t.size() / 20, mm.instance_count); n.visible = nb > 0
	if nb == 0: mm.visible_instance_count = 0; return 0
	t.resize(mm.instance_count * 20); mm.buffer = t; mm.visible_instance_count = nb; return nb

func suit(cam: Camera3D) -> bool:
	## Vrai si les arbres proches ont changé (boules d'ombre à recopier).
	var o := cam.global_position; var d := -cam.global_basis.z; var bouge := Vector2(o.x - _oeil.x, o.z - _oeil.z).length() > 1.0
	if not bouge and d.distance_to(_vise) < .05 and absf(cam.fov - _champ) < 1.0: return false
	_oeil = o; _vise = d; _champ = cam.fov; var pl := cam.get_frustum(); var r := seuils.w + 1.5; var t := []; var pres := []
	for e in _mm: t.append([PackedFloat32Array(), PackedFloat32Array()])
	for j in range(floori((o.z - r) / CASE), floori((o.z + r) / CASE) + 1):
		for i in range(floori((o.x - r) / CASE), floori((o.x + r) / CASE) + 1):
			for k: int in _cases.get(Vector2i(i, j), PackedInt32Array()):
				var a: Array = _a[k]; var x := float(a[0]) - o.x; var z := float(a[1]) - o.z; var dd := sqrt(x * x + z * z)
				if dd > r: continue
				var e := int(a[2]); var s: float = a[3]; var c := Vector3(a[0], _h[k] + COURONNE[e][0] * s, a[1])
				if dd < 40.0: pres.append([dd, k])
				var vu := true; var g: float = (COURONNE[e][0] + 2.5) * s + 2.6
				for q in range(2, 6): if pl[q].distance_to(c) > g: vu = false; break
				if not vu: continue
				if dd < seuils.y + 1.2: _ecrit(t[e][0], a, _h[k], 0.0)
				if dd > seuils.x - 1.2: _ecrit(t[e][1], a, _h[k], 1.0)
	tris = 0
	for e in _mm.size():
		for n in 2: tris += _remplit(_mm[e][n], t[e][n], get_node("%s_%s" % [["pommier", "chene", "hetre", "peuplier", "sapin", "buisson"][e], ["pres", "milieu"][n]])) * int(_n_tri[e][n])
	if tris > _plafond and _serre > .45: _regle(maxf(_serre * .88, .45)); _oeil = Vector3(1e9, 0, 0)
	elif tris < _plafond * .55 and _serre < 1.0: _regle(minf(_serre * 1.06, 1.0))
	if Vector2(o.x - _pose.x, o.z - _pose.z).length() < 1.5: return false
	_pose = o; pres.sort_custom(func(p, q): return p[0] < q[0]); var om := []; var nb := 0; var nc := 0
	for e in _mm: om.append(PackedFloat32Array())
	for i in 8: boules[i] = Vector4.ZERO
	for p in pres:
		var a: Array = _a[p[1]]; var e := int(a[2]); var s: float = a[3]
		if om[e].size() < _nb_ombres * 20: _ecrit(om[e], a, _h[p[1]], 2.0)
		if nb < 8 and s * COURONNE[e][1] > .9: boules[nb] = Vector4(a[0], _h[p[1]] + COURONNE[e][0] * s, a[1], COURONNE[e][1] * s); nb += 1
		if nc < _corps.size() and TRONC[e] > 0.0:
			var f := _corps[nc]; (f.shape as CylinderShape3D).radius = TRONC[e] * s * 1.08; f.position = Vector3(a[0], _h[p[1]] + 1.6, a[1]); nc += 1
	for i in range(nc, _corps.size()): _corps[i].position = Vector3(0, -80, i * 3)
	for e in _mm.size(): _remplit(_ombre[e], om[e], get_node(["pommier", "chene", "hetre", "peuplier", "sapin", "buisson"][e] + "_ombre"))
	return true
