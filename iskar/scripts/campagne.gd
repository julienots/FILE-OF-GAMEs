class_name Campagne extends Node3D
## Tout ce qui peuple l'île hors des immeubles : hameaux, cultures, haies, lignes électriques, éoliennes, pompes, côte, rochers, place de Concorde, dépôts des régions. Plan : data/campagne.json (tools/make_champs.py).
var m: Monde
var d := {}
var hameaux := []          # [Vector2, angle]
var _img: Image
var _bat := {}             # cases occupées par un bâtiment
var _solides := {}         # corps communs par carreau de 64 m
var _pales := []
var _bals := []
var _flots := []
var _phare: Node3D
var _t := 0.0
func peupler(monde: Monde) -> void:
	m = monde; d = JSON.parse_string(FileAccess.get_file_as_string("res://data/campagne.json")); _img = (load("res://tex/champs.png") as Texture2D).get_image(); if _img.is_compressed(): _img.decompress()
	for q in d["hameaux"]: hameaux.append([Vector2(q[0], q[1]), float(q[2])])
	_hameaux(); _lignes(); _machines(); _cote(); _rochers(); _place(); _depots()
## Parcelle ou bâtiment : pas d'arbre sauvage ici.
func occupe(x: float, z: float) -> bool:
	var u := clampi(int((x + 1025.0) / 2052.0 * 1024.0), 0, 1023); var v := clampi(int((z + 1025.0) / 2052.0 * 1024.0), 0, 1023); return _img.get_pixel(u, v).r > 0.05 or _bat.has(Vector2i(int(floor(x / 16)), int(floor(z / 16))))
func _occuper(x: float, z: float, r: float) -> void:
	for i in range(int(floor((x - r) / 16)), int(floor((x + r) / 16)) + 1): for j in range(int(floor((z - r) / 16)), int(floor((z + r) / 16)) + 1): _bat[Vector2i(i, j)] = true
func _xf(q: Array, dy := 0.0) -> Transform3D: var e := float(q[3]); return Transform3D(Basis(Vector3.UP, q[2]).scaled(Vector3.ONE * e), Vector3(q[0], m.h(q[0], q[1]) + dy, q[1]))
## Posé le long de la pente (clôtures, murets, glissières).
func _pente(q: Array) -> Transform3D:
	var x := Vector3(cos(q[2]), 0, -sin(q[2])); var a := m.h(q[0] - x.x * 1.5, q[1] - x.z * 1.5); var b := m.h(q[0] + x.x * 1.5, q[1] + x.z * 1.5); x = (x * 3.0 + Vector3.UP * (b - a)).normalized(); var z := x.cross(Vector3.UP).normalized(); return Transform3D(Basis(x, z.cross(x) * 1.0, z), Vector3(q[0], (a + b) / 2, q[1]))
func _semer(n: String, xf: Array, loin: float, cols := [], ombre := true, metal := false, cote := 110.0) -> void:
	var c := {}; for i in xf.size(): var o: Vector3 = xf[i].origin; c.get_or_add(Vector2i(int(floor(o.x / cote)), int(floor(o.z / cote))), []).append(i)
	for k in c:
		var l: Array = c[k]; var f := Objets.foule(n, l.map(func(i): return xf[i]), l.map(func(i): return cols[i % cols.size()]) if not cols.is_empty() else [], loin, ombre); add_child(f)
		if metal: for j in l.size(): var x: Transform3D = xf[l[j]]; var t: Vector3 = Engin.T[n]["b"]; m._metal(n, x, [m.bloc(x.origin + Vector3.UP * t.y / 2, t if n != "mat_drapeau" else Vector3(0.3, 13, 0.3), x.basis.get_euler().y)], f.multimesh, j, null, cols[l[j] % cols.size()] if not cols.is_empty() else Color(0.5, 0.5, 0.5))
## Obstacle fixe : regroupé dans un corps par carreau.
func _solide(c: Vector3, t: Vector3, rot: float, bois := false) -> void:
	var k := Vector2i(int(floor(c.x / 64)), int(floor(c.z / 64))); if not _solides.has(k): var s := StaticBody3D.new(); s.collision_layer = 1; add_child(s); _solides[k] = s
	var f := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = t; f.shape = x; f.position = c; f.rotation.y = rot; _solides[k].add_child(f)
func _hameaux() -> void:
	var o: Dictionary = d["objets"]; var dim := {"ferme": Vector3(7.2, 8.4, 11.0), "logis": Vector3(6.6, 6.0, 8.4), "grange": Vector3(11.0, 9.0, 18.0)}
	for n in dim:
		for q in o[n]:
			var x := _xf(q, -0.15); var i := Objets.noeud(n, Color.WHITE, 900); i.transform = x; add_child(i); _occuper(q[0], q[1], 9.0); var t: Vector3 = dim[n]; _solide(x.origin + Vector3.UP * t.y * 0.42, Vector3(t.x, t.y * 0.86, t.z), q[2]); if n == "ferme": var c := x * Vector3(0.6, 1.3, 7.4); _solide(c, Vector3(5.2, 2.8, 3.8), q[2])
	for q in o["silo"]: m.engin_fixe("silo", q[0], q[1], q[2], 1.0, Color.WHITE, 900); _occuper(q[0], q[1], 3)
	for q in o["tracteur"]: m.engin_fixe("tracteur", q[0], q[1], q[2], 1.0, Color.WHITE, 260)
	_semer("botte", o["botte"].map(func(q): return _xf(q, -0.05)), 280.0); for q in o["botte"]: _solide(Vector3(q[0], m.h(q[0], q[1]) + 0.65, q[1]), Vector3(1.24, 1.3, 1.3), q[2])
	_semer("barriere", o["barriere"].map(_pente), 170.0, [], true); _semer("muret", o["muret"].map(_pente), 190.0, [], true)
	for q in o["muret"]: _solide(Vector3(q[0], m.h(q[0], q[1]) + 0.45, q[1]), Vector3(3.1, 1.0, 0.45), q[2])
	var r := RandomNumberGenerator.new(); r.seed = 77; Arbres.haies(self, o["haie"].map(func(q): return [_xf(q, -0.1), m._vert(r) * 0.92]))
	Arbres.planter(self, o["arbre"].map(func(q): return [_xf(q, -0.2), 3 + r.randi() % 2, m._vert(r)]))
	_semer("souche", o["souche"].map(_xf), 120.0); _semer("rondins", o["rondins"].map(_xf), 170.0); _semer("panneau", o["panneau"].map(_xf), 170.0)
	_semer("glissiere", o["glissiere"].map(_pente), 220.0, [], false, true); _semer("poteau", o["poteau"].map(_xf), 420.0, [], true, false, 220.0); for q in o["poteau"]: _solide(Vector3(q[0], m.h(q[0], q[1]) + 4, q[1]), Vector3(0.3, 8.4, 0.3), 0)
	# Rue de terre battue bordée de fleurs : jardinières et bancs
	var ja := []; for h in hameaux: var u := Vector2.from_angle(h[1]); for k in [-28, 9, 30]: var p: Vector2 = h[0] + u * k + u.orthogonal() * (6.4 if k > 0 else -6.4); ja.append(Transform3D(Basis(Vector3.UP, -h[1] + PI / 2), m.sol(Vector3(p.x, 0, p.y))))
	_semer("jardiniere", ja, 130.0, [Color(0.85, 0.12, 0.10), Color(0.92, 0.70, 0.15), Color(0.80, 0.25, 0.50)])
func _cable(l: Array, mt: Material, loin: float) -> MeshInstance3D:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_LINES); var o: Vector3 = l[0][0]
	for q in l: # chaînette
		for i in 12: for k in 2: var t := float(i + k) / 12.0; var p: Vector3 = q[0].lerp(q[1], t); p.y -= 4.0 * q[2] * t * (1.0 - t); s.add_vertex(p - o)
	var n := MeshInstance3D.new(); n.mesh = s.commit(); n.material_override = mt; n.position = o; n.visibility_range_end = loin; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n); return n
func _lignes() -> void:
	var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.035, 0.035, 0.04); mt.roughness = 0.7; var o: Dictionary = d["objets"]; var py := []
	for q in o["pylone"]: py.append(m.engin_fixe("pylone", q[0], q[1], q[2], 1.0, Color.WHITE, 900)); _occuper(q[0], q[1], 5)
	for l in d["lignes"]:
		for i in l.size() - 1:
			var a: Metal = py[int(l[i])]; var b: Metal = py[int(l[i + 1])]; var s := []
			for e in [[-4.2, 16.5], [4.2, 16.5], [-5.4, 20.5], [5.4, 20.5], [-3.8, 24.5], [3.8, 24.5]]: s.append([a.xf * Vector3(e[0], e[1], 0), b.xf * Vector3(e[0], e[1], 0), 3.2])
			s.append([a.xf * Vector3(0, 29.4, 0), b.xf * Vector3(0, 29.4, 0), 2.0]); var n := _cable(s, mt, 620.0); a.lies.append(n); b.lies.append(n)
	for l in d["fils"]:
		for i in l.size() - 1: var a := _xf(o["poteau"][int(l[i])]); var b := _xf(o["poteau"][int(l[i + 1])]); _cable([-0.8, -0.3, 0.3, 0.8].map(func(x): return [a * Vector3(x, 7.86, 0.1), b * Vector3(x, 7.86, 0.1), 0.7]), mt, 260.0)
func _machines() -> void:
	var o: Dictionary = d["objets"]
	for q in o["eolienne"]: var e := m.engin_fixe("eolienne", q[0], q[1], q[2], 1.0, Color.WHITE, 2000); var p := Objets.noeud("pales", Color.WHITE, 2000); p.position = Vector3(0, 49.4, -1.9); p.rotation.z = randf() * TAU; e.noeud.add_child(p); _pales.append([p, randf_range(0.75, 1.15)]); _occuper(q[0], q[1], 8)
	for q in o["pompe"]: var e := m.engin_fixe("pompe", q[0], q[1], q[2], 1.0, Color.WHITE, 700); var p := Objets.noeud("balancier", Color.WHITE, 700); p.position = Vector3(0, 4.95, 0); e.noeud.add_child(p); _bals.append([p, randf() * TAU, randf_range(0.9, 1.3)])
	for q in o["chateau_eau"]: m.engin_fixe("chateau_eau", q[0], q[1], q[2], 1.0, Color.WHITE, 1200); _occuper(q[0], q[1], 6)
func _cote() -> void:
	var o: Dictionary = d["objets"]; var q: Array = o["phare_mer"][0]; var ph := Objets.noeud("phare_mer", Color.WHITE, 2200); ph.transform = _xf(q, -0.4); add_child(ph); _solide(ph.position + Vector3.UP * 14, Vector3(6.4, 29, 6.4), 0); _occuper(q[0], q[1], 12)
	_phare = Node3D.new(); _phare.position = ph.position + Vector3.UP * 26.9; add_child(_phare); var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/faisceau.gdshader")
	for s in 2: var c := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 9.0; cy.bottom_radius = 0.7; cy.height = 190; cy.radial_segments = 20; cy.rings = 1; cy.cap_top = false; cy.cap_bottom = false; c.mesh = cy; c.material_override = mt; c.rotation = Vector3(PI / 2, s * PI, 0); c.position = Vector3(0, 0, 95) * (1 if s == 0 else -1); c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _phare.add_child(c)
	for b in o["voilier"]: var e := m.engin_fixe("voilier", b[0], b[1], b[2], b[3], Color.WHITE, 1500, -m.h(b[0], b[1])); _flots.append([e.noeud, randf() * TAU])
	for b in o["barque"]: var n := Objets.noeud("barque", Color.WHITE, 420); n.transform = _xf(b); n.position.y = 0.0; add_child(n); _flots.append([n, randf() * TAU])
func _rochers() -> void:
	var mt := m._matiere("roche"); var c := {}
	for q in d["rochers"]:
		var e: float = q[3]; var y := m.h(q[0], q[1]); var n := m.normale(q[0], q[1]); var b := Basis(Quaternion(Vector3.UP, (n + Vector3.UP).normalized())) * Basis(Vector3.UP, q[2]); c.get_or_add(Vector3i(int(floor(q[0] / 128)), int(floor(q[1] / 128)), int(q[4])), []).append([Transform3D(b.scaled(Vector3.ONE * e), Vector3(q[0], y - 0.12 * e, q[1])), Color(q[5], q[6], clampf(1.0 - q[5] * 2.0 - q[6] * 2.0, 0, 1), fposmod(q[0] * 7.3, 1.0))]); if e > 0.75: _solide(Vector3(q[0], y + e * 0.3, q[1]), Vector3(1.5, 1.3, 1.6) * e, q[2])
	for k in c: var l: Array = c[k]; var f := Objets.foule(["rocher_a", "rocher_b", "rocher_c"][k.z], l.map(func(q): return q[0]), l.map(func(q): return q[1]), 420.0); f.material_override = mt; add_child(f)
## La place de Concorde : fontaines, mâts, massifs, terrasses, marché, réverbères.
func _place() -> void:
	var sol := func(x: float, z: float) -> Vector3: return m.sol(Vector3(x, 0, z))
	var fo := []; var ja := []; var la := []; var ma := []; var bn := []; var ta := []; var st := []; var ki := []
	for s in 4: var a := PI / 4 + s * PI / 2; var p: Vector3 = sol.call(cos(a) * 47, sin(a) * 47); fo.append(Transform3D(Basis(), p)); for k in 4: _solide(p + Vector3.UP * 0.4, Vector3(9.6, 0.8, 4.0), k * PI / 4); if k == 0: _solide(p + Vector3.UP * 1.6, Vector3(1.4, 2.8, 1.4), 0)
	for k in 16: var a := TAU * (k + 0.5) / 16; la.append(Transform3D(Basis(Vector3.UP, -a + PI), sol.call(cos(a) * 58, sin(a) * 58)))
	for k in 24: var a := TAU * k / 24; if k % 6 != 0: ja.append(Transform3D(Basis(Vector3.UP, -a), sol.call(cos(a) * 62.5, sin(a) * 62.5)))
	for k in 24: var a := TAU * (k + 0.5) / 24; if k % 6 != 0 and k % 6 != 5: bn.append(Transform3D(Basis(Vector3.UP, -a - PI / 2), sol.call(cos(a) * 64.5, sin(a) * 64.5)))
	for s in 4: for c in [-1, 1]: for k in 2: var v := Vector2(c * 9.0, 30 + k * 16).rotated(s * PI / 2); ma.append(Transform3D(Basis(), sol.call(v.x, v.y)))
	var r := RandomNumberGenerator.new(); r.seed = 5
	for s in 4: # terrasses de café dans les angles
		for i in 9: var a := PI / 4 + s * PI / 2 + (i % 5 - 2) * 0.052 + (0.026 if i > 4 else 0.0); var ra := 72.5 - (3.3 if i > 4 else 0.0); ta.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU), sol.call(cos(a) * ra, sin(a) * ra)))
	for s: int in [0, 2]: for i in 4: var a := s * PI / 2 + PI / 4 + (0.25 + i * 0.09) * (1 if s == 0 else -1); st.append(Transform3D(Basis(Vector3.UP, -a - PI / 2), sol.call(cos(a) * 55, sin(a) * 55)))
	for a in [PI / 2 + 0.32, -PI / 2 + 0.32]: ki.append(Transform3D(Basis(), sol.call(cos(a) * 60, sin(a) * 60)))
	var fl := [Color(0.80, 0.14, 0.10), Color(0.92, 0.68, 0.14), Color(0.75, 0.22, 0.48), Color(0.92, 0.88, 0.80)]; var pa := [Color(0.62, 0.10, 0.08), Color(0.78, 0.74, 0.64), Color(0.10, 0.24, 0.20)]
	_semer("fontaine", fo, 320.0, [], true, false, 400); _semer("jardiniere", ja, 190.0, fl, true, false, 400); _semer("lampadaire", la, 260.0, [], true, true, 400); _semer("mat_drapeau", ma, 320.0, [], true, true, 400); _semer("banc", bn, 160.0, [], true, true, 400); _semer("table", ta, 150.0, pa, true, false, 400); _semer("stand", st, 200.0, [Color(0.55, 0.10, 0.08), Color(0.10, 0.28, 0.20), Color(0.12, 0.20, 0.42)], true, false, 400); _semer("kiosque", ki, 200.0, [], true, true, 400)
	for x in ja: _solide(x.origin + Vector3.UP * 0.35, Vector3(0.9, 0.7, 2.6), x.basis.get_euler().y)
	for x in st: _solide(x.origin + Vector3.UP * 0.5, Vector3(2.9, 1.0, 1.1), x.basis.get_euler().y)
	var hv := []; for ra: float in [24.9, 37.1]: for k in int(TAU * ra / 1.25): var a := TAU * k / int(TAU * ra / 1.25); var p := Vector2.from_angle(a) * ra; if minf(absf(p.x), absf(p.y)) > 4.6 and absf(absf(p.x) - absf(p.y)) * 0.707 > 2.2: hv.append([Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(0.58, 0.40, 0.58) * r.randf_range(0.92, 1.08)), sol.call(p.x, p.y)), Color(0.42, 0.50, 0.40)])
	Arbres.haies(self, hv)
	# Eau des fontaines
	var je := MultiMesh.new(); je.transform_format = MultiMesh.TRANSFORM_3D; je.mesh = _jets(); je.instance_count = 4; for i in 4: je.set_instance_transform(i, fo[i])
	var ji := MultiMeshInstance3D.new(); ji.multimesh = je; var jm := ShaderMaterial.new(); jm.shader = load("res://shaders/jet.gdshader"); jm.set_shader_parameter("bruit", load("res://tex/clouds.png")); ji.material_override = jm; ji.visibility_range_end = 240; ji.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(ji)
	# Drapeaux
	var pl := PlaneMesh.new(); pl.size = Vector2(3.0, 1.9); pl.subdivide_width = 12; pl.subdivide_depth = 4; pl.orientation = PlaneMesh.FACE_Z; pl.center_offset = Vector3(1.5, 0, 0); var dm := ShaderMaterial.new(); dm.shader = load("res://shaders/drapeau.gdshader"); var i0 := 0
	for q in m.metaux: if q.genre == "mat_drapeau": var n := MeshInstance3D.new(); n.mesh = pl; n.material_override = dm; n.position = q.xf.origin + Vector3(0.08, 11.8, 0); n.rotation.y = -0.44; n.visibility_range_end = 320; add_child(n); n.set_instance_shader_parameter("teinte", i0 % 2); q.lies.append(n); i0 += 1
func _jets() -> ArrayMesh: # nappes d'eau paraboliques, du panache au bassin
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 30
	for q in [[0.05, 4.25, 1.5, 0.62, 3.62, 0.30], [0.98, 3.66, 0.05, 1.55, 2.38, 0.55], [2.06, 2.42, 0.06, 2.85, 0.60, 0.7]]: # rayon et hauteur de départ, flèche, rayon et hauteur d'arrivée, densité
		var o := func(i: int, k: int) -> void: var t := k / 8.0; var a := TAU * i / n; var ra := lerpf(q[0], q[3], t); s.set_color(Color(q[5], t, 0)); s.set_normal(Vector3(cos(a), 0.3, sin(a)).normalized()); s.set_uv(Vector2(float(i) / n, t)); s.add_vertex(Vector3(cos(a) * ra, lerpf(q[1], q[4], t * t) + q[2] * 4.0 * t * (1.0 - t), sin(a) * ra))
		for i in n: for k in 8: o.call(i, k); o.call(i + 1, k); o.call(i, k + 1); o.call(i + 1, k); o.call(i + 1, k + 1); o.call(i, k + 1)
	return s.commit()
## Matériel entassé dans les régions tenues par la Directive.
func _depots() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 12; var bi := []; var ca := []; var tu := []; var sa := []; var te := []; var at := []
	var li := func(x: float, z: float) -> bool: return m.biome_route(x, z) > 6.5
	var pile := func(x: float, z: float) -> void:
		var k := r.randi() % 3; var a := r.randf() * TAU
		if k == 0: for i in r.randi_range(3, 9): var p := Vector2(x, z) + Vector2((i % 3) * 0.68 - 0.7, (i / 3) * 0.68 - 0.7).rotated(a) + Vector2(r.randf(), r.randf()) * 0.08; bi.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU), m.sol(Vector3(p.x, 0, p.y))))
		elif k == 1:
			for i in r.randi_range(2, 5): var p := Vector2(x, z) + Vector2((i % 2) * 1.25, (i / 2) * 1.45).rotated(a); ca.append(Transform3D(Basis(Vector3.UP, -a + r.randf_range(-0.12, 0.12)), m.sol(Vector3(p.x, 0, p.y)))); if r.randf() < 0.45: ca.append(Transform3D(Basis(Vector3.UP, -a + r.randf_range(-0.4, 0.4)), m.sol(Vector3(p.x, 0, p.y)) + Vector3.UP * 1.0))
		else: tu.append(Transform3D(Basis(Vector3.UP, a), m.sol(Vector3(x, 0, z))))
	for q in [[690, 90, 122, 90], [-60, 660, 126, 110], [-660, 380, 80, 52], [-520, -560, 62, 30]]:
		var n := 0; var es := 0; var ilot := Vector2.ZERO; var reste := 0
		for k in 7: # gros matériel laissé dehors
			for e2 in 40: var v := Vector2(q[0], q[1]) + Vector2.from_angle(r.randf() * TAU) * sqrt(r.randf()) * float(q[2]); if li.call(v.x, v.y) and m.h(v.x, v.y) > 1.5 and _libre(v.x, v.y, 9.0): m.engin_fixe(["container", "camion", "container", "container", "camion", "container", "tracteur"][k], v.x, v.y, snappedf(r.randf() * TAU, PI / 8), 1.0, [Color(0.50, 0.15, 0.09), Color(0.42, 0.40, 0.30), Color(0.12, 0.24, 0.34), Color(0.24, 0.28, 0.20), Color(0.16, 0.18, 0.20), Color(0.55, 0.40, 0.12), Color.WHITE][k], 420); _pris.append(v); break
		while n < q[3] and es < 2600:
			es += 1; if reste <= 0: ilot = Vector2(q[0], q[1]) + Vector2.from_angle(r.randf() * TAU) * sqrt(r.randf()) * float(q[2]); reste = r.randi_range(4, 9)
			reste -= 1; var x: float = ilot.x + r.randfn(0, 4.5); var z: float = ilot.y + r.randfn(0, 4.5); if not li.call(x, z) or m.h(x, z) < 1.5 or not _libre(x, z, 3.2) or Vector2(x, z).distance_to(Vector2(-60, 640)) < 12: continue
			pile.call(x, z); _pris.append(Vector2(x, z)); n += 1
	for i in 6: te.append(Transform3D(Basis(Vector3.UP, PI / 2 + r.randf_range(-0.05, 0.05)), m.sol(Vector3(-612 - (i % 2) * 14, 0, 380 + (i / 2) * 13 - 6)))) # campement du désert
	for q in [[-690, 350, 17], [-20, 650, 18], [672, 20, 17], [-545, -590, 16]]: for i in 9: var a := TAU * i / 9 + 0.35; if i % 3 != 2: var p := Vector2(q[0], q[1]) + Vector2.from_angle(a) * float(q[2]); if li.call(p.x, p.y) and _libre(p.x, p.y, 2.0): sa.append(Transform3D(Basis(Vector3.UP, -a + PI / 2), m.sol(Vector3(p.x, 0, p.y))))
	_semer("bidon", bi, 130.0, [Color(0.12, 0.26, 0.40), Color(0.52, 0.10, 0.07), Color(0.60, 0.42, 0.10), Color(0.16, 0.20, 0.16)], true, true); _semer("caisse", ca, 150.0); _semer("tuyaux", tu, 200.0, [], true, true); _semer("tente", te, 300.0); _semer("sacs", sa, 170.0)
	for x in ca: _solide(x.origin + Vector3.UP * 0.5, Vector3(1, 1, 1.2), x.basis.get_euler().y)
	for x in te: _solide(x.origin + Vector3.UP * 1.1, Vector3(5.2, 2.2, 8.0), x.basis.get_euler().y)
	for x in sa: _solide(x.origin + Vector3.UP * 0.45, Vector3(3.8, 0.9, 0.5), x.basis.get_euler().y)
var _pris := []
func _libre(x: float, z: float, r: float) -> bool: # ni machine, ni conteneur, ni bâtiment
	for q in _pris: if q.distance_to(Vector2(x, z)) < r: return false
	for k in m.metaux: var o := k.xf.origin; if absf(o.x - x) < 30 and absf(o.z - z) < 30: var t: Vector3 = Engin.T[k.genre]["b"] * k.ech; if Vector2(o.x - x, o.z - z).length() < maxf(t.x, t.z) * (0.62 if k.genre != "navire" else 0.3) + r * 0.7: return false
	for q in [[-500, -590, 12], [-486, -590, 12], [-472, -590, 12], [-500, -564, 12], [-486, -564, 12], [-472, -564, 12]]: if Vector2(q[0], q[1]).distance_to(Vector2(x, z)) < q[2]: return false
	return true
func _process(dt: float) -> void:
	_t += dt; var c := get_viewport().get_camera_3d(); if c == null: return
	var o := c.global_position; var v := 1.0 + m.orage * 1.6
	for q in _pales: q[0].rotation.z += dt * q[1] * v
	for q in _bals: if is_instance_valid(q[0]): q[0].rotation.x = 0.24 * sin(_t * q[2] + q[1])
	for q in _flots: var n: Node3D = q[0]; if n.visible and n.global_position.distance_squared_to(o) < 490000: var y := n.rotation.y; n.rotation = Vector3(sin(_t * 0.9 + q[1]) * 0.035, y, sin(_t * 0.7 + q[1] * 2.0) * 0.07); n.position.y = sin(_t * 0.8 + q[1]) * 0.12
	_phare.rotation.y += dt * 0.55; _phare.visible = m.heure < 6.6 or m.heure > 17.6 or m.orage > 0.6
