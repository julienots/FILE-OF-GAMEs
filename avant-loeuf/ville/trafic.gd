extends Node3D
## Voitures, camions, autobus, tramway : tableaux plats, un tampon par modèle et par distance. Ils roulent à droite sur le réseau des rues, klaxonnent, s'emboutissent, fuient.
enum {VIDE, GARE, ROULE, EPAVE, VOL, AIR}
const NOMS := ["berline", "petite", "coupe", "traction", "police", "camionnette", "autobus", "tramway", "camion", "camion_armee", "char", "helicoptere", "avion"]
const TAILLE := [2.0, 1.8, 1.9, 2.1, 2.0, 2.6, 3.8, 4.4, 3.2, 3.4, 4.2, 4.0, 5.0]
const LONG := [4.35, 3.7, 4.1, 4.5, 4.35, 4.4, 9.2, 10.4, 6.6, 6.6, 6.4, 3.2, 9.0]
const LARGE := [1.68, 1.52, 1.62, 1.72, 1.68, 1.9, 2.46, 2.2, 2.24, 2.24, 3.05, 2.2, 6.0]
const HAUT := [1.5, 1.44, 1.32, 1.54, 1.5, 2.2, 2.96, 3.1, 2.75, 2.75, 2.5, 2.9, 2.6]
const TOUR := [2.07, 1.88, 2.0, 2.26, 2.07, 2.13, 3.0, 2.26, 2.89, 2.89, .16, 1.0, 1.0]
const PEINTURES := [Color(.05, .055, .065), Color(.62, .60, .52), Color(.16, .26, .36), Color(.36, .06, .05), Color(.24, .34, .28), Color(.44, .47, .49), Color(.70, .66, .55), Color(.30, .16, .10), Color(.42, .52, .56), Color(.56, .42, .16)]
const NB := [26, 38, 52, 70]
const PLACES_MM := [14, 40]
var ville: Node3D
var n := 0
var pos := PackedVector3Array()
var cap := PackedFloat32Array()
var genre := PackedByteArray()
var etat := PackedByteArray()
var _de := PackedInt32Array()
var _vers := PackedInt32Array()
var _but := PackedVector3Array()
var _vite := PackedFloat32Array()
var _voulu := PackedFloat32Array()
var _roue := PackedFloat32Array()
var _braque := PackedFloat32Array()
var _froisse := PackedFloat32Array()
var _teinte := PackedColorArray()
var _min := PackedFloat32Array()
var _penche := PackedFloat32Array()
var _vols := {}
var _airs := {}
var reserve := 90                                 # voitures qui peuvent encore arriver d'ailleurs
var _mm := []
var _buf := []
var _nb := []
var _ombres: MultiMeshInstance3D
var _phares: MultiMeshInstance3D
var _bph := PackedFloat32Array()
var _im := 0
var _nuit := 0.0
var _klax := 0.0
var _retour := 3.0
var _corps: Array[StaticBody3D] = []
var _formes: Array[BoxShape3D] = []               # une par modèle, partagées : rien n'est redimensionné en jeu

func batit() -> void:
	name = "Trafic"
	for g in 13:
		var mat: ShaderMaterial = ville.matiere("vehicule", {"veh_col": load("res://matieres_ville/veh_col.webp"), "veh_mat": load("res://matieres_ville/veh_mat.webp"), "couche": float(g)}); var l := []; var b := []
		for e in 2:
			var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = true; m.use_custom_data = true; m.mesh = load("res://matieres_ville/maillages/veh_%s_%d.res" % [NOMS[g], e]); m.instance_count = PLACES_MM[e]; m.visible_instance_count = 0
			var mi := MultiMeshInstance3D.new(); mi.multimesh = m; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-700, -20, -700), Vector3(1400, 500, 1400)); mi.visible = false; add_child(mi); l.append(mi); var t := PackedFloat32Array(); t.resize(PLACES_MM[e] * 20); b.append(t)
		_mm.append(l); _buf.append(b); _nb.append(PackedInt32Array([0, 0]))
		if g % 4 == 3: await get_tree().process_frame
	_ombres = preload("res://ville/taches.gd").cree(ville, 140); var q := PlaneMesh.new(); q.size = Vector2(9, 13); var mp := MultiMesh.new(); mp.transform_format = MultiMesh.TRANSFORM_3D; mp.mesh = q; mp.instance_count = 60; mp.visible_instance_count = 0; _bph.resize(720)
	_phares = MultiMeshInstance3D.new(); _phares.multimesh = mp; _phares.material_override = ville.matiere("faisceau"); (_phares.material_override as ShaderMaterial).render_priority = -3; _phares.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _phares.custom_aabb = AABB(Vector3(-700, -20, -700), Vector3(1400, 200, 1400)); add_child(_phares)
	var m: int = NB[3]; pos.resize(m); cap.resize(m); genre.resize(m); etat.resize(m); _de.resize(m); _vers.resize(m); _but.resize(m); _vite.resize(m); _voulu.resize(m); _roue.resize(m); _braque.resize(m); _froisse.resize(m); _teinte.resize(m); _min.resize(m); _penche.resize(m)
	for g in 13: var bo := BoxShape3D.new(); bo.size = Vector3(LARGE[g] * .9, HAUT[g] * 1.9, LONG[g] * .95); _formes.append(bo)
	for k in 8: var s := StaticBody3D.new(); s.collision_layer = 1; s.collision_mask = 0; var c := CollisionShape3D.new(); c.shape = _formes[0]; c.position.y = .7; s.add_child(c); s.position = Vector3(0, -90, k * 8); add_child(s); _corps.append(s)
	n = NB[ville.niveau_q]; var f: Node3D = ville.foule
	for i in n:
		var a: int = randi() % f.noeuds.size(); var z: int = i % 10
		for essai in 60:
			a = randi() % f.noeuds.size(); var zo: String = ville.zone(f.noeuds[a])
			if zo == ("village" if z < 1 else ("faubourgs" if z < 4 else "capitale")): break
		_arrive(i, a, i % 5 < 2)
	for q2: Array in [["place", 4, Vector3(-24, 0, -4)], ["place", 3, Vector3(20, 0, 14)], ["arrivee", 5, Vector3(-9, 0, -34)], ["place", 1, Vector3(9, 0, 18)]]:       # le village n'est pas désert
		var i: int = randi() % n; _arrive(i, f._pres(ville.lieu(q2[0]) + q2[2]), true); genre[i] = q2[1]
func qualite(q: int) -> void: n = NB[q]
func nuit(x: float) -> void: _nuit = x
## Met une voiture sur le réseau : garée le long du trottoir ou roulant.
func _arrive(i: int, a: int, garee: bool) -> void:
	var f: Node3D = ville.foule; var v: PackedInt32Array = f.voisins[a]; var b: int = v[randi() % v.size()]; var l: Array = f.liens[Vector2i(mini(a, b), maxi(a, b))]; var essai := 0
	while l[0] < 2.0 and essai < 30: a = randi() % f.noeuds.size(); v = f.voisins[a]; b = v[randi() % v.size()]; l = f.liens[Vector2i(mini(a, b), maxi(a, b))]; essai += 1
	var z: String = ville.zone(f.noeuds[a]); var t := randf(); genre[i] = randi() % 4 if t < .68 else (5 if t < .82 else (8 if t < .90 or z != "capitale" else 6))
	if z == "capitale" and i % 13 == 5: genre[i] = 7; garee = false
	_teinte[i] = PEINTURES[randi() % PEINTURES.size()]
	if genre[i] == 6: _teinte[i] = Color(.10, .24, .16)
	if genre[i] == 7: _teinte[i] = Color(.34, .07, .05)
	if genre[i] == 5: _teinte[i] = [Color(.42, .44, .45), Color(.30, .36, .42), Color(.52, .50, .42)][randi() % 3]
	if genre[i] == 8: _teinte[i] = [Color(.16, .30, .24), Color(.40, .10, .07), Color(.18, .24, .36)][randi() % 3]
	_de[i] = a; _vers[i] = b; _but[i] = _voie(a, b, b, i); var p := _voie(a, b, a, i); var k := randf(); etat[i] = GARE if garee else ROULE; _froisse[i] = 0.0; _braque[i] = 0.0; _vite[i] = 0.0; _voulu[i] = randf_range(6.5, 10.0); _min[i] = randf()
	if garee:
		var d: Vector3 = f.noeuds[b] - f.noeuds[a]; d.y = 0; d = d.normalized(); p = f.noeuds[a].lerp(f.noeuds[b], .5) + Vector3(-d.z, 0, d.x) * (l[0] - LARGE[genre[i]] * .5 - .15); pos[i] = p
		if ville.sur_pont(p.x, p.z) >= 0.0: etat[i] = ROULE
	else: pos[i] = p.lerp(_but[i], k)
	for j in i: if etat[j] != VIDE and pos[j].distance_squared_to(pos[i]) < 49.0: etat[i] = VIDE; break
	pos[i].y = ville.hauteur(pos[i].x, pos[i].z); var e: Vector3 = f.noeuds[b] - f.noeuds[a]; cap[i] = atan2(-e.x, -e.z)
func _voie(a: int, b: int, c: int, i: int) -> Vector3:
	var f: Node3D = ville.foule; var d: Vector3 = f.noeuds[b] - f.noeuds[a]; var l: Array = f.liens[Vector2i(mini(a, b), maxi(a, b))]; return f.noeuds[c] + Vector3(-d.z, 0, d.x).normalized() * (l[0] * .44 if genre[i] != 7 else l[0] * .2)

func _process(dt: float) -> void:
	if not ville.pret: return
	_im += 1; _klax -= dt; _retour -= dt; var oeil: Vector3 = ville.vue_o; var dir: Vector3 = ville.vue_d; var ta: float = ville.vue_t; var h: Vector3 = ville.cible.global_position if is_instance_valid(ville.cible) else Vector3(1e6, 0, 0); _ombres.vide(); var np := 0; var v2: float = [18.0, 28.0, 38.0, 60.0][ville.niveau_q] / ville.vue_z; v2 *= v2; var li: float = [220.0, 320.0, 460.0, 600.0][ville.niveau_q]; li *= li
	for c in _nb: c[0] = 0; c[1] = 0
	for i in n:
		var e := etat[i]
		if e == VIDE: continue
		var v := pos[i] - oeil; var d := v.length_squared(); var k0 := v.dot(dir); var ou := maxf(k0, 0.0) * ta + 6.0; var vu := d < li and k0 > -6.0 and (d < 100.0 or d - k0 * k0 < ou * ou); var rang := (i + _im) & 3 if d > 3600.0 else 0
		if e == VOL: _vole(i, dt); continue
		if e == ROULE and rang == 0: _roule(i, dt if d <= 3600.0 else dt * 4.0, h)
		if e == GARE:
			_min[i] -= dt
			if _min[i] < 0.0:
				_min[i] = randf_range(.5, 1.2)
				if pos[i].distance_to(h) < 14.0 + ville.taille * 3.0 and ville.taille > 1.8 and randf() < .18: etat[i] = ROULE; _voulu[i] = 13.0
		if e == AIR:
			if vu: var a: Array = _airs[i]; _pose(genre[i], 0 if d < v2 else 1, Transform3D(Basis(a[1], a[2]) * Basis(Vector3.UP, cap[i]), pos[i]), _teinte[i], _roue[i], 0.0, _froisse[i], 0.0)
			_en_air(i, dt); continue
		if not vu: continue
		var c := cos(cap[i]); var s := sin(cap[i]); var x := Transform3D(Basis(Vector3(c, 0, -s), Vector3.UP, Vector3(s, 0, c)), pos[i] if rang == 0 or e != ROULE else pos[i] - Vector3(s, 0, c) * _vite[i] * dt * rang)       # entre deux décisions, un lointain continue tout droit
		if absf(_penche[i]) > .004: x.basis = x.basis * Basis(Vector3.RIGHT, _penche[i])
		_pose(genre[i], 0 if d < v2 else 1, x, _teinte[i], _roue[i], _braque[i], _froisse[i], _nuit if e == ROULE else _nuit * .15)
		if d < 40000.0: _ombres.ajoute(x.origin, c, s, LARGE[genre[i]] * .5, LONG[genre[i]] * .5, HAUT[genre[i]] * (1.0 - .6 * _froisse[i]), 1.0)
		if _nuit > .05 and e == ROULE and np < 60 and d < 40000.0: var o := np * 12; np += 1; var q: Vector3 = pos[i] - x.basis.z * (LONG[genre[i]] * .5 + 6.3); _bph[o] = c; _bph[o + 2] = s; _bph[o + 3] = q.x; _bph[o + 5] = 1.0; _bph[o + 7] = q.y; _bph[o + 8] = -s; _bph[o + 10] = c; _bph[o + 11] = q.z
	if ville.armee: ville.armee.materiel(self, oeil, dir, v2)
	for g in 13:
		for e in 2:
			var k: int = _nb[g][e]; var mi: MultiMeshInstance3D = _mm[g][e]; mi.visible = k > 0
			if k > 0: mi.multimesh.visible_instance_count = k; mi.multimesh.buffer = _buf[g][e]
	_ombres.pose(); _phares.visible = np > 0
	if np > 0: _phares.multimesh.visible_instance_count = np; _phares.multimesh.buffer = _bph
	if _im % 10 == 0: _solides(h)
	if _retour < 0.0: _retour = 2.5; _renforts(h)
func _pose(g: int, e: int, x: Transform3D, te: Color, a: float, b: float, c: float, d: float) -> void:
	var k: int = _nb[g][e]
	if k >= PLACES_MM[e] and e == 0: e = 1; k = _nb[g][1]
	if k >= PLACES_MM[e]: return
	_nb[g][e] = k + 1; var o := k * 20; var t: PackedFloat32Array = _buf[g][e]; var q := x.basis; var p := x.origin
	t[o] = q.x.x; t[o + 1] = q.y.x; t[o + 2] = q.z.x; t[o + 3] = p.x; t[o + 4] = q.x.y; t[o + 5] = q.y.y; t[o + 6] = q.z.y; t[o + 7] = p.y; t[o + 8] = q.x.z; t[o + 9] = q.y.z; t[o + 10] = q.z.z; t[o + 11] = p.z; t[o + 12] = te.r; t[o + 13] = te.g; t[o + 14] = te.b; t[o + 15] = 1.0; t[o + 16] = a; t[o + 17] = b; t[o + 18] = c; t[o + 19] = d; 
## Quand elle est encore petite, les voitures proches lui barrent la route.
func _solides(h: Vector3) -> void:
	var k := 0
	if ville.taille < 2.6:
		for i in n:
			if k >= _corps.size(): break
			if etat[i] in [GARE, ROULE, EPAVE] and pos[i].distance_squared_to(h) < 250.0:
				var c := _corps[k]; k += 1; var f: CollisionShape3D = c.get_child(0)
				if c.position.distance_squared_to(pos[i]) > .002: c.transform = Transform3D(Basis(Vector3.UP, cap[i]), pos[i])
				if f.shape != _formes[genre[i]]: f.shape = _formes[genre[i]]
	for j in range(k, _corps.size()): if _corps[j].position.y > -80.0: _corps[j].position = Vector3(0, -90, j * 8)
func _renforts(h: Vector3) -> void:
	if reserve <= 0: return
	for i in n:
		if etat[i] != VIDE: continue
		for essai in 8:
			var a: int = randi() % ville.foule.noeuds.size(); var d: float = ville.foule.noeuds[a].distance_to(h)
			if d > 90.0 + ville.taille * 3.0 and d < 300.0 + ville.taille * 5.0: _arrive(i, a, false); reserve -= 1; return

# --- Conduite
func _roule(i: int, dt: float, h: Vector3) -> void:
	_min[i] -= dt; var f: Node3D = ville.foule; var g := genre[i]; var v := _but[i] - pos[i]; v.y = 0.0; var d := v.length(); var av := Vector3(-sin(cap[i]), 0, -cos(cap[i])); var ecart := wrapf(atan2(-v.x, -v.z) - cap[i], -PI, PI)
	if _min[i] < 0.0:
		_min[i] = randf_range(.25, .4); var dh := pos[i].distance_to(h); var peur: float = f.portee_peur() * 1.2; _voulu[i] = 9.0 if g != 7 else 6.5
		if dh < peur or absf(ecart) > .6: _voulu[i] = 15.0 if absf(ecart) < .5 else 5.0
		if dh < peur and ville.taille > 1.8:
			if _klax < 0.0 and randf() < .5: _klax = randf_range(.4, 1.6); ville.klaxon.emit(pos[i])
			if (h - pos[i]).normalized().dot(av) > .25 and dh > ville.taille: _demi_tour(i)
		for j in n:       # distance avec celui de devant ; dans la panique, on emboutit
			if j == i or etat[j] == VIDE or etat[j] == VOL: continue
			var w := pos[j] - pos[i]; var l := w.length()
			if l < 14.0 and w.dot(av) > l * .86:
				if etat[j] == GARE and absf(w.dot(Vector3(av.z, 0, -av.x))) > 1.55: continue
				if l < (LONG[g] + LONG[genre[j]]) * .5 + .4:
					if _vite[i] > 9.0:
						_froisse[i] = maxf(_froisse[i], .22); _froisse[j] = maxf(_froisse[j], .15); etat[i] = EPAVE; ville.vitres.emit(pos[i], 3.0)
						if ville.effets: ville.effets.accident(pos[i] + av * 2.0)
					_voulu[i] = 0.0
				else: _voulu[i] = minf(_voulu[i], maxf(0.0, (l - LONG[g] * .5 - 4.0) * 1.6))
	_vite[i] = move_toward(_vite[i], minf(_voulu[i], 3.5 + d * .9 if absf(ecart) > .35 else 99.0), dt * (5.0 if _vite[i] < _voulu[i] else 11.0))
	if d < 3.2 or (d < 8.0 and v.dot(av) < 0.0):
		var a := _vers[i]; var vo: PackedInt32Array = f.voisins[a]; var m := -1; var s := -1e9
		for k in vo:
			var l: Array = f.liens[Vector2i(mini(a, k), maxi(a, k))]
			if l[0] < 1.9: continue
			var q := randf() - (3.0 if k == _de[i] else 0.0); var e: Vector3 = (f.noeuds[k] - f.noeuds[a]).normalized(); q += e.dot(av) * .9
			if pos[i].distance_to(h) < 90.0: q += 1.6 * e.dot((pos[i] - h).normalized())
			if f.voisins[k].size() < 2: q -= 2.0
			if q > s: s = q; m = k
		if m < 0: etat[i] = GARE; return
		_de[i] = a; _vers[i] = m; _but[i] = _voie(a, m, m, i)
	var tour := clampf(ecart, -1.0, 1.0); _braque[i] = lerpf(_braque[i], clampf(tour, -.55, .55), minf(dt * 8.0, 1.0)); cap[i] += clampf(ecart, -dt * (.5 + _vite[i] * .28), dt * (.5 + _vite[i] * .28)) * minf(_vite[i], 1.0)
	av = Vector3(-sin(cap[i]), 0, -cos(cap[i])); pos[i] += av * _vite[i] * dt; _roue[i] = fposmod(_roue[i] + _vite[i] * dt / TOUR[g], 1.0); var l2: float = LONG[g] * .32; var y0: float = ville.hauteur(pos[i].x + av.x * l2, pos[i].z + av.z * l2); var y1: float = ville.hauteur(pos[i].x - av.x * l2, pos[i].z - av.z * l2); pos[i].y = lerpf(pos[i].y, (y0 + y1) * .5, minf(dt * 12.0, 1.0)); _penche[i] = lerpf(_penche[i], clampf(atan2(y0 - y1, l2 * 2.0), -.3, .3), minf(dt * 9.0, 1.0))
func _demi_tour(i: int) -> void: var a := _de[i]; _de[i] = _vers[i]; _vers[i] = a; _but[i] = _voie(_de[i], a, a, i)

# --- Ce que la poule leur fait
func mange(p: Vector3, r: float, force: float, bouche: Callable, c: Dictionary) -> void:
	var q := 0
	for i in n:
		if etat[i] == VIDE or etat[i] == VOL or TAILLE[genre[i]] > force: continue
		var v := pos[i] + Vector3.UP * .7 - p; var d := v.length()
		if d > r + LONG[genre[i]] * .4: continue
		if etat[i] != EPAVE or _froisse[i] < .5: q += 1
		_vols[i] = [pos[i], 0.0, clampf(.34 + d * .02 + q * .03, .34, .95), bouche, Vector3(randf_range(-1, 1), randf_range(-.4, .4), randf_range(-1, 1)).normalized()]; etat[i] = VOL; _airs.erase(i)
	c["voitures"] += q
func _vole(i: int, dt: float) -> void:
	var v: Array = _vols[i]; v[1] += dt / v[2]; var b: Vector3 = v[3].call() if (v[3] as Callable).is_valid() else v[0]
	if v[1] >= 1.0: etat[i] = VIDE; _vols.erase(i); ville.avale.emit("voitures", b); return
	var x: Transform3D = ville.foule.courbe(v[0], b, v[1], 1.4, v[4], .7); x.basis = x.basis * Basis(Vector3.UP, cap[i]); _pose(genre[i], 0, x, _teinte[i], fposmod(v[1] * 4.0, 1.0), 0.0, _froisse[i], _nuit)
func ecrase(p: Vector3, r: float, force: float, c: Dictionary) -> void:
	for i in n:
		if etat[i] == VIDE or etat[i] >= VOL or _froisse[i] > .8: continue
		var d := pos[i] - p; d.y = 0.0
		if d.length() > r + LARGE[genre[i]] * .5: continue
		if force >= TAILLE[genre[i]] * 1.15:
			_aplatit(i)
			if not c.is_empty(): c["voitures"] += 1
		elif force > TAILLE[genre[i]] * .55: _lance(i, d.normalized() * 3.0 + Vector3.UP * 1.5, .2)
func _aplatit(i: int) -> void:
	etat[i] = EPAVE; _froisse[i] = 1.0; _vite[i] = 0.0; ville.tombe.emit(pos[i], 1.2); ville.vitres.emit(pos[i], 2.0)
	if ville.effets:
		ville.effets.accident(pos[i])
		if randf() < .35: ville.effets.explosion(pos[i] + Vector3.UP, 3.0)
func _lance(i: int, v: Vector3, f: float) -> void: etat[i] = AIR; _airs[i] = [v, Vector3(randf_range(-1, 1), randf_range(-.3, .3), randf_range(-1, 1)).normalized(), 0.0, f]
func _en_air(i: int, dt: float) -> void:
	var a: Array = _airs[i]; a[0] += Vector3.DOWN * 12.0 * dt; pos[i] += a[0] * dt; a[2] += dt * 1.6 * a[3] * 5.0; var y: float = ville.hauteur(pos[i].x, pos[i].z)
	if pos[i].y < y and a[0].y < 0.0:
		pos[i].y = y; etat[i] = EPAVE; _froisse[i] = maxf(_froisse[i], a[3]); _airs.erase(i); ville.tombe.emit(pos[i], 1.5)
		if ville.effets: ville.effets.accident(pos[i])
func souffle(p: Vector3, dir: Vector3, r: float, force: float) -> void:
	var u := dir.normalized()
	for i in n:
		if etat[i] == VIDE or etat[i] >= VOL: continue
		var v := pos[i] - p; var d := v.length()
		if d < r and v.dot(u) > d * .45 and force > TAILLE[genre[i]] * .5: var k := clampf(force / TAILLE[genre[i]], .5, 3.0) * lerpf(1.0, .4, d / r); _lance(i, u * 6.0 * k + Vector3.UP * 3.4 * k, .55)
func cri(p: Vector3, r: float) -> void:
	for i in n:
		if pos[i].distance_to(p) > r: continue
		if etat[i] == ROULE: _min[i] = 0.0; _voulu[i] = 15.0
		if randf() < .15: ville.klaxon.emit(pos[i])
func proche(p: Vector3, force: float, _g: String):
	var m := -1; var d := 1e18
	for i in n:
		if etat[i] == VIDE or etat[i] >= VOL or TAILLE[genre[i]] > force or _froisse[i] > .8: continue
		var e := pos[i].distance_squared_to(p)
		if e < d: d = e; m = i
	return null if m < 0 else pos[m]
