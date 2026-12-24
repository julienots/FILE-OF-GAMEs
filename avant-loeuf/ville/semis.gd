extends Node3D
## Arbres et mobilier (matieres_ville/semis.json) : un tampon par genre, refait quand l'oeil bouge ou qu'un objet part. Les petits comptent comme « gens » (1 point), les gros comme « arbres ».
const ARBRES := {"a:platane": ["hetre", 2, 5.0], "a:chene": ["chene", 1, 5.5], "a:pommier": ["pommier", 0, 3.0], "a:peuplier": ["peuplier", 3, 5.5], "a:sapin": ["sapin", 4, 5.0], "a:buisson": ["buisson", 5, 1.3]}
const DUR := {"muret": Vector3(4.0, 1.4, .5), "cloture": Vector3(2.4, 1.0, .2), "reverbere": Vector3(.3, 3, .3), "lampe": Vector3(.2, 3, .2), "poteau": Vector3(.3, 4, .3), "colonne": Vector3(1.2, 3, 1.2), "kiosque": Vector3(2.2, 2.5, 2.2), "fontaine": Vector3(3.6, 1.0, 3.6), "statue": Vector3(3, 4, 3), "charrette": Vector3(1.4, 1.2, 2.2), "etal": Vector3(2.3, .9, 1.1), "a:platane": Vector3(.6, 4, .6), "a:chene": Vector3(.7, 4, .7), "a:peuplier": Vector3(.5, 4, .5), "a:sapin": Vector3(.5, 4, .5), "a:pommier": Vector3(.4, 2, .4)}
const CASE := 40.0
enum {LA, PARTI, VOLE, TOMBE_}
var ville: Node3D
var n := 0
var pos := PackedVector3Array()
var genre := PackedByteArray()
var _angle := PackedFloat32Array()
var _ech := PackedFloat32Array()
var etat := PackedByteArray()
var force_ := PackedFloat32Array()               # par genre
var _h := PackedFloat32Array()
var _r := PackedFloat32Array()
var noms: Array = []
var _cases := {}
var _mm := []                                     # par genre : [fixes, en l'air] ; arbres : [près, milieu, en l'air]
var _loin: MultiMeshInstance3D
var _ombres: MultiMeshInstance3D
var _bouge := {}                                  # i -> [sorte, avancée, durée, départ, bouche ou axe, axe]
var _oeil := Vector3(1e9, 0, 0)
var _vise := Vector3.ZERO
var _sale := true
var _attente := 0.0
var _corps: Array[StaticBody3D] = []
var _im := 0
var portee := 1.0
var _pret := {}                                   # case -> blocs tout prêts
var _gros := PackedFloat32Array()                 # par genre : part de la portée où il se voit
var _ibuisson := -1
var _k := -1                                      # rangement en cours : case suivante, puis tampon suivant
var _pg := -1
var _x0 := 0
var _z0 := 0
var _nx := 0
var _nz := 0
var _tan := 1.0
var _p_arb := 0.0
var _p_ob := 0.0
var _p_dm := 0.0
var _p_pr := 0.0
var _tt := []
var _tl := PackedFloat32Array()
var _toa := PackedFloat32Array()
var _too := PackedFloat32Array()
var _formes := {}                                 # nom -> BoxShape3D partagée

func batit() -> void:
	name = "Semis"; var j: Dictionary = (load("res://matieres_ville/semis.json") as JSON).data; noms = j["noms"]; var pl: Array = j["poses"]; n = pl.size(); pos.resize(n); genre.resize(n); _angle.resize(n); _ech.resize(n); etat.resize(n); var ma := {}; var sc: Node = (load("res://matieres/arbres.glb") as PackedScene).instantiate()
	for m: MeshInstance3D in sc.find_children("*", "MeshInstance3D", true, false): ma[String(m.name)] = m.mesh
	sc.free(); var mo: ShaderMaterial = ville.matiere("objet"); var mb: ShaderMaterial = ville.matiere("arbre_ville", {"feuillage": load("res://matieres/feuillage.png")})
	for g: String in noms:
		if ARBRES.has(g): var a: Array = ARBRES[g]; force_.append(a[2]); var b: AABB = ma[a[0] + "_pres"].get_aabb(); _h.append(b.end.y); _r.append(b.size.x * .5); _mm.append([_multi(ma[a[0] + "_pres"], mb, 24), _multi(ma[a[0] + "_milieu"], mb, 260), _multi(ma[a[0] + "_milieu"], mb, 10)])
		else: var i: Dictionary = j["genres"][g]; force_.append(i["force"]); _h.append(i["h"]); _r.append(i["r"]); var me: Mesh = load("res://matieres_ville/maillages/obj_%s.res" % g); _mm.append([_multi(me, mo, 160), _multi(me, mo, 12)])
	await get_tree().process_frame
	for i in n:
		var p: Array = pl[i]; genre[i] = int(p[0]); pos[i] = Vector3(p[1], ville.hauteur(p[1], p[2]) - .02, p[2]); _angle[i] = p[3]; _ech[i] = p[4]; var c := Vector2i(floori(p[1] / CASE), floori(p[2] / CASE))
		if not _cases.has(c): _cases[c] = PackedInt32Array()
		_cases[c].append(i)
	_ibuisson = noms.find("a:buisson")
	for g in noms.size(): _gros.append(clampf(maxf(_h[g], _r[g] * 1.5) * .55, .45, 2.2))
	var fait := 0
	for c: Vector2i in _cases:
		_prepare(c); fait += 1
		if fait % 60 == 0: await get_tree().process_frame
	for d: String in DUR: var bo := BoxShape3D.new(); bo.size = DUR[d]; _formes[d] = bo
	var q := QuadMesh.new(); q.size = Vector2.ONE; q.center_offset = Vector3(0, .5, 0); _loin = _multi(q, ville.matiere("arbre_ville_loin", {"image": load("res://matieres/arbres_loin.png")}), 1300); _ombres = preload("res://ville/taches.gd").cree(ville, 700)
	for k in 12: var s := StaticBody3D.new(); s.collision_layer = 1; s.collision_mask = 0; var c := CollisionShape3D.new(); c.shape = _formes["muret"]; s.add_child(c); s.position = Vector3(k * 6, -95, 40); add_child(s); _corps.append(s)
func _multi(me: Mesh, m: Material, nb: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = me; mm.instance_count = nb; mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-700, -20, -700), Vector3(1400, 300, 1400)); mi.visible = false; add_child(mi); return mi
func qualite(q: int) -> void: portee = [.55, .75, 1.0, 1.5][q]; _sale = true
func transfo(i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, _angle[i]).scaled(Vector3.ONE * _ech[i]), pos[i])

func _process(dt: float) -> void:
	if not ville.pret: return
	_im += 1; _attente -= dt; var o: Vector3 = ville.vue_o
	if _k < 0 and _attente <= 0.0 and (_sale or o.distance_to(_oeil) > 2.0 + maxf(o.y - ville.taille, 0.0) * .05 or ville.vue_d.dot(_vise) < .985): _attente = .08; _commence()
	if _k >= 0: _tranche(350)
	if not _bouge.is_empty(): _anime(dt)
	if _im % 12 == 0: _solides()
func _met(t: PackedFloat32Array, x: Transform3D, a: float, b: float, c := 0.0, d := 0.0) -> void:
	t.append_array([x.basis.x.x, x.basis.y.x, x.basis.z.x, x.origin.x, x.basis.x.y, x.basis.y.y, x.basis.z.y, x.origin.y, x.basis.x.z, x.basis.y.z, x.basis.z.z, x.origin.z, 1, 1, 1, 1, a, b, c, d])       # la couleur est obligatoire : sans elle, le moteur lit n'importe quoi
static func _pose(mi: MultiMeshInstance3D, t: PackedFloat32Array) -> void:
	var nb := mini(t.size() / 20, mi.multimesh.instance_count); mi.visible = nb > 0
	if nb > 0: t.resize(mi.multimesh.instance_count * 20); mi.multimesh.buffer = t; mi.multimesh.visible_instance_count = nb
## Chaque case garde ses exemplaires tout prêts (tampons par genre) : ranger la vue, c'est recoller des blocs. _tranche étale le travail sur plusieurs images.
func _prepare(c: Vector2i) -> Dictionary:
	var k := {"g": {}, "loin": PackedFloat32Array(), "bas": PackedFloat32Array(), "oa": PackedFloat32Array(), "oo": PackedFloat32Array(), "arbre": false}
	for i: int in _cases[c]:
		if etat[i] != LA: continue
		var g := genre[i]; var a: bool = _mm[g].size() == 3; var e := _ech[i]; var ti := fposmod(_angle[i] * .77, 1.0); var cs := cos(_angle[i]); var s := sin(_angle[i]); var p := pos[i]
		if not k.g.has(g): k.g[g] = PackedFloat32Array()
		_met(k.g[g], transfo(i), ti if a else 0.0, 0.0 if a else e)
		if a: k.arbre = true; var h: float = maxf(_h[g] * 1.04, _r[g] * 2.1) * e; _met(k.bas if g == _ibuisson else k.loin, Transform3D(Basis.IDENTITY, p), ti, ARBRES[noms[g]][1], h * 340.0 / 384.0, h); k.oa.append_array([1, 0, 0, p.x, 0, 1, 0, p.y, 0, 0, 1, p.z, _r[g] * e * .62, _r[g] * e * .62, _h[g] * e * .55, .8])
		else: k.oo.append_array([cs, 0, s, p.x, 0, 1, 0, p.y, -s, 0, cs, p.z, minf(_r[g], .35 if noms[g] in ["reverbere", "lampe", "poteau"] else 9.0) * .8, minf(_r[g] * .8, .25), _h[g], .9])
	_pret[c] = k; return k
func _commence() -> void:
	_oeil = ville.vue_o; _vise = ville.vue_d; _sale = false; var zoom: float = portee / ville.vue_z; var haute := maxf(_oeil.y - 12.0, 0.0); _p_arb = 380.0 * portee; _p_ob = minf((60.0 + haute * .5) * zoom, 170.0); _p_dm = (46.0 + haute * .9) * zoom; _p_pr = 15.0 * zoom
	var R := maxf(_p_arb, _p_ob); _x0 = floori((_oeil.x - R) / CASE); _z0 = floori((_oeil.z - R) / CASE); _nx = floori((_oeil.x + R) / CASE) + 1 - _x0; _nz = floori((_oeil.z + R) / CASE) + 1 - _z0; _k = 0; _tl = PackedFloat32Array(); _tt = []; _ombres.vide(); _toa = PackedFloat32Array(); _too = PackedFloat32Array(); _tan = ville.vue_t * 1.25
	for g in noms.size(): _tt.append([PackedFloat32Array(), PackedFloat32Array()])
func _tranche(budget: int) -> void:
	var fin := Time.get_ticks_usec() + budget; var total := _nx * _nz
	while _k < total:
		var c := Vector2i(_x0 + _k % _nx, _z0 + _k / _nx); _k += 1
		if not _cases.has(c): continue
		var dx := (c.x + .5) * CASE - _oeil.x; var dz := (c.y + .5) * CASE - _oeil.z; var d2 := sqrt(dx * dx + dz * dz); var dc := d2 - CASE * .7
		if dc > _p_arb and dc > _p_ob: continue
		var kd := dx * _vise.x + dz * _vise.z - _oeil.y * _vise.y; var tot := dx * dx + dz * dz + _oeil.y * _oeil.y; var ou := maxf(kd, 0.0) * _tan + CASE * .85
		if kd < -CASE * .75 or tot - kd * kd > ou * ou: continue
		var k: Dictionary = _pret[c] if _pret.has(c) else _prepare(c)
		if k.arbre:
			if dc < _p_pr:       # case toute proche : arbre par arbre
				for i: int in _cases[c]:
					var g := genre[i]
					if etat[i] != LA or _mm[g].size() != 3: continue
					var ti := fposmod(_angle[i] * .77, 1.0); _met(_tt[g][0] if pos[i].distance_to(_oeil) < _p_pr + _r[g] and _tt[g][0].size() < 24 * 20 else _tt[g][1], transfo(i), ti, 0.0)
			elif dc < _p_dm:
				for g: int in k.g: if _mm[g].size() == 3: _tt[g][1].append_array(k.g[g])
			elif dc < _p_arb:
				_tl.append_array(k.loin)
				if dc < _p_arb * .5: _tl.append_array(k.bas)
			if dc < 150.0: _toa.append_array(k.oa)
		if dc < _p_ob * 2.2:
			for g: int in k.g: if _mm[g].size() == 2 and dc < _p_ob * _gros[g]: _tt[g][0].append_array(k.g[g])
			if dc < 60.0: _too.append_array(k.oo)
		if Time.get_ticks_usec() > fin: return
	if _pg < 0: _pg = 0
	while _pg < noms.size():       # tampons remis un par un
		var g := _pg; _pg += 1; _pose(_mm[g][0], _tt[g][0])
		if _mm[g].size() == 3: _pose(_mm[g][1], _tt[g][1])
		if Time.get_ticks_usec() > fin: return
	_pose(_loin, _tl); _ombres.colle(_too); _ombres.colle(_toa); _ombres.pose(); _pg = -1; _k = -1
## Ce qui vole, tombe ou coule dans le sol.
func _anime(dt: float) -> void:
	var t := {}
	for i: int in _bouge.keys():
		var b: Array = _bouge[i]; b[1] += dt / b[2]; var x: Transform3D; var g := genre[i]
		if b[0] == VOLE:
			var bo: Vector3 = b[4].call() if (b[4] as Callable).is_valid() else b[3].origin
			if b[1] >= 1.0: _bouge.erase(i); etat[i] = PARTI; ville.avale.emit("arbres" if force_[g] > 1.45 else "objets", bo); continue
			x = ville.foule.courbe(b[3].origin, bo, b[1], _h[g] * .3, b[5], _h[g] * .15); x.basis = x.basis * b[3].basis
			if _mm[g].size() == 3: x.basis = x.basis.scaled(Vector3.ONE * (1.0 - .6 * smoothstep(.3, 1.0, b[1])))
		else:       # couché, puis avalé par la terre
			if b[1] >= 1.0: _bouge.erase(i); etat[i] = PARTI; continue
			var u: float = b[1] * b[2]; var a := minf(u * u * 2.2, 1.5) - (.06 * sin(minf((u - .83) * 14.0, PI)) if u > .83 else 0.0); x = Transform3D(Basis(b[5], a) * b[3].basis, b[3].origin - Vector3.UP * maxf(u - 7.0, 0.0) * .5)
		if not t.has(g): t[g] = PackedFloat32Array()
		_met(t[g], x, 1.0, 0.0)
	for g in noms.size():
		if t.has(g): _pose(_mm[g][-1], t[g])
		else: _mm[g][-1].visible = false
func _solides() -> void:
	var k := 0
	if ville.taille < 6.0 and is_instance_valid(ville.cible):
		var h: Vector3 = ville.cible.global_position
		for i in autour(h, 9.0):
			if k >= _corps.size(): break
			var g := genre[i]; var no: String = noms[g]
			if etat[i] != LA or not DUR.has(no) or force_[g] < ville.taille * .8: continue
			var s := _corps[k]; k += 1; var t: Vector3 = DUR[no]; var f: CollisionShape3D = s.get_child(0); var x := Transform3D(Basis(Vector3.UP, _angle[i]), pos[i] + Vector3.UP * t.y * .5)
			if not s.transform.is_equal_approx(x): s.transform = x
			if f.shape != _formes[no]: f.shape = _formes[no]
	for q in range(k, _corps.size()): if _corps[q].position.y > -80.0: _corps[q].position = Vector3(q * 6, -95, 40)
func autour(p: Vector3, r: float) -> PackedInt32Array:
	var o := PackedInt32Array()
	for z in range(floori((p.z - r) / CASE), floori((p.z + r) / CASE) + 1):
		for x in range(floori((p.x - r) / CASE), floori((p.x + r) / CASE) + 1):
			for i: int in _cases.get(Vector2i(x, z), PackedInt32Array()): if etat[i] == LA and Vector2(pos[i].x - p.x, pos[i].z - p.z).length_squared() < r * r: o.append(i)
	return o
func _efface(i: int) -> void: _pret.erase(Vector2i(floori(pos[i].x / CASE), floori(pos[i].z / CASE))); _sale = true
func _compte(g: int, c: Dictionary) -> void: if not c.is_empty(): c["arbres" if force_[g] > 1.45 else "gens"] += 1

func mange(p: Vector3, r: float, force: float, bouche: Callable, c: Dictionary) -> void:
	for i in autour(p, r + 1.0):
		var g := genre[i]
		if force_[g] > force or p.y - r > pos[i].y + _h[g] * _ech[i]: continue
		etat[i] = VOLE; _efface(i); _compte(g, c); _bouge[i] = [VOLE, 0.0, clampf(.26 + pos[i].distance_to(p) * .02 + _bouge.size() * .008, .26, .7), transfo(i), bouche, Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()]; _eteint(i)
func ecrase(p: Vector3, r: float, force: float, c: Dictionary) -> void:
	for i in autour(p, r + .5):
		var g := genre[i]
		if force_[g] * .9 > force: continue
		_couche(i, pos[i] - p); _compte(g, c)
func _couche(i: int, d: Vector3) -> void:
	d.y = 0.0; d = d.normalized() if d.length() > .05 else Vector3.RIGHT; etat[i] = TOMBE_; _efface(i); _bouge[i] = [TOMBE_, 0.0, 9.0, transfo(i), null, Vector3.UP.cross(d).normalized()]; _eteint(i)
	if _h[genre[i]] > 2.5: ville.tombe.emit(pos[i], _h[genre[i]] * _ech[i] * .3)
func _eteint(i: int) -> void: if noms[genre[i]] in ["reverbere", "lampe"]: ville.ombres.tache(pos[i], 13.0, 0.0, 1.0)
func souffle(p: Vector3, dir: Vector3, r: float, force: float) -> void:
	var u := dir.normalized()
	for i in autour(p, r):
		var v := pos[i] - p
		if v.dot(u) > v.length() * .45 and force_[genre[i]] < force * 1.1: _couche(i, u)
func proche(p: Vector3, force: float, _g: String):
	for r in [30.0, 90.0, 300.0]:
		var m := -1; var d := 1e18
		for i in autour(p, r):
			if force_[genre[i]] > force: continue
			var e := pos[i].distance_squared_to(p)
			if e < d: d = e; m = i
		if m >= 0: return pos[m]
	return null
