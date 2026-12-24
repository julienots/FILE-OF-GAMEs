extends Node3D
## Les habitants : tableaux plats, aucun noeud par personne. Ils suivent le réseau des rues (ville.json, « reseau »), vaquent, lèvent la tête, comprennent, fuient.
## Dessin : un tampon par corps et par étage de détail ; l'animation est dans une texture (gens.gdshader).
enum {LIBRE, CALME, REGARDE, VU, FIGE, COURT, ENTRE, VOL, AIR, TOMBE}
enum {IDLE, MARCHE, COURSE, PANIQUE, OEIL, SURSAUT, BLOTTI, CRIE, CHUTE, MARCHE_F, COURSE_F, VISE, TIRE, IDLE_B}
const NB := [200, 320, 460, 640]
const PLACES_MM := [14, 60, 200]
const PORTEE := [Vector3(7, 26, 110), Vector3(9, 36, 170), Vector3(13, 46, 240), Vector3(20, 70, 320)]
const TEINTES := [Color(1.0, .97, .90), Color(.78, .88, 1.08), Color(1.10, .74, .66), Color(.80, 1.0, .84), Color(1.12, .98, .70), Color(.62, .66, .76), Color(1.25, 1.22, 1.14), Color(.92, .78, .96), Color(.86, .76, .66), Color(1.12, .92, .88)]
var ville: Node3D
var n := 0                                        # places ouvertes
var pos := PackedVector3Array()
var but := PackedVector3Array()
var etat := PackedByteArray()
var _cap := PackedFloat32Array()
var _vers := PackedInt32Array()                   # noeud visé, noeud quitté
var _de := PackedInt32Array()
var _cote := PackedFloat32Array()                 # écart latéral voulu, -1..1
var _vite := PackedFloat32Array()
var _min := PackedFloat32Array()
var _anim := PackedByteArray()
var _ph := PackedFloat32Array()
var _corps := PackedByteArray()
var _teinte := PackedColorArray()
var _nerf := PackedFloat32Array()
var _maison := PackedInt32Array()
var _vols := {}                                   # i -> [départ, avancée, durée, bouche, axe]
var _airs := {}                                   # i -> vitesse
var noeuds := PackedVector3Array()
var voisins: Array[PackedInt32Array] = []
var liens := {}                                   # (a, b) -> [demi-chaussée, trottoir]
var bornes := []
var _os: ImageTexture
var _dedans := {}
var _alarmes: Array = []                          # [p, portée, fin]
var _mm := []                                     # [corps][étage]
var _buf := []
var _nb := []
var _ombres: MultiMeshInstance3D
var _chap: MultiMesh
var _nchap := 0
var _chaps: Array = []
var _im := 0
var _dts := [.016, .016, .016, .016]
var _pres_l := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
var _viv := [0, 0, 0, 0]
var _omb := PackedFloat32Array()
var _omb_v := PackedFloat32Array()
var _heure := 0.0
var _mat: ShaderMaterial
var _gn := {}                                      # noeuds du réseau par cases de 40 m
var _relance := 0.0
var _pi := PackedVector2Array()                   # avancée des animations : durée, boucle
var vivants := 0

func batit() -> void:
	name = "Foule"; var re: Dictionary = ville.plan["reseau"]
	for q in re["n"]: noeuds.append(Vector3(q[0], ville.hauteur(q[0], q[1]), q[1])); voisins.append(PackedInt32Array())
	for l in re["l"]: var a := int(l[0]); var b := int(l[1]); voisins[a].append(b); voisins[b].append(a); liens[Vector2i(mini(a, b), maxi(a, b))] = [float(l[2]), float(l[3])]
	var j: Dictionary = (load("res://matieres_ville/gens.json") as JSON).data; bornes = j["anims"]; _os = ImageTexture.create_from_image(load("res://matieres_ville/gens.res")); var pb := PackedVector4Array()
	for b in bornes: var k := pb.size(); var pas: bool = k == MARCHE or k == COURSE or k == PANIQUE; pb.append(Vector4(b[0], b[1], (1.0 if b[3] > .5 else -1.0) / (b[2] * (1.26 if k == MARCHE else (3.6 if pas else 1.0))), 1.0 if pas else 0.0)); _pi.append(Vector2(b[2], b[3]))
	for i in noeuds.size():
		var k := Vector2i(floori(noeuds[i].x / 40.0), floori(noeuds[i].z / 40.0))
		if not _gn.has(k): _gn[k] = PackedInt32Array()
		_gn[k].append(i)
	var mat: ShaderMaterial = ville.matiere("gens", {"os": _os, "peaux": load("res://matieres_ville/gens.webp"), "bornes": pb, "total": int(j["total"]), "nos": int(j["os"])})
	_mat = mat
	for c in 13:
		var l := []; var bu := []
		for e in 3:
			var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = true; m.use_custom_data = true; m.mesh = load("res://matieres_ville/maillages/gens_%d_%d.res" % [c, e]); m.instance_count = PLACES_MM[e]; m.visible_instance_count = 0
			var mi := MultiMeshInstance3D.new(); mi.multimesh = m; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-700, -20, -700), Vector3(1400, 300, 1400)); mi.visible = false; add_child(mi); l.append(mi); var t := PackedFloat32Array(); t.resize(PLACES_MM[e] * 20); bu.append(t)
		_mm.append(l); _buf.append(bu); _nb.append(PackedInt32Array([0, 0, 0]))
	_ombres = preload("res://ville/taches.gd").cree(ville, 320); _chapeaux(); var m: int = NB[3]
	pos.resize(m); but.resize(m); etat.resize(m); _cap.resize(m); _vers.resize(m); _de.resize(m); _cote.resize(m); _vite.resize(m); _min.resize(m); _anim.resize(m); _ph.resize(m); _corps.resize(m); _teinte.resize(m); _nerf.resize(m); _maison.resize(m)
	n = NB[ville.niveau_q]; _peuple(); await get_tree().process_frame
func qualite(q: int) -> void: n = NB[q]
## Répartit la population : beaucoup de monde au village d'abord, puis partout.
func _peuple() -> void:
	var par := [[], [], [], []]
	for i in noeuds.size(): var z: int = ville.ZONES.find(ville.zone(noeuds[i])); par[z].append(i)
	for i in n:
		var z := 0 if i % 20 < 4 else (1 if i % 20 < 10 else (2 if i % 20 < 19 else 3)); var k: int = par[z][randi() % par[z].size()]
		if i % 20 == 0 and i < 160: k = _pres(ville.lieu("arrivee") + Vector3(randf_range(-14, 8), 0, randf_range(-60, -14)))
		elif i % 20 == 1: k = _pres(ville.lieu("place") + Vector3(randf_range(-26, 26), 0, randf_range(-26, 26)))
		_nait(i, k, k, randf() < .62)
func _pres(p: Vector3) -> int:
	var m := 0; var d := 1e18; var x := floori(p.x / 40.0); var z := floori(p.z / 40.0)
	for r in [1, 3, 40]:
		for j in range(z - r, z + r + 1):
			for i in range(x - r, x + r + 1):
				for k: int in _gn.get(Vector2i(i, j), PackedInt32Array()):
					var e := noeuds[k].distance_squared_to(p)
					if e < d: d = e; m = k
		if d < 1e17: break
	return m
func _nait(i: int, a: int, _b: int, marche: bool) -> void:
	_corps[i] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 1, 6, 10][randi() % 14]; _teinte[i] = (TEINTES[randi() % TEINTES.size()] as Color) * randf_range(.85, 1.15); _nerf[i] = randf(); _cote[i] = randf_range(.3, 1.0) * (1 if randf() < .5 else -1); _maison[i] = -1; _ph[i] = randf(); _min[i] = randf() * .6
	var v := voisins[a]; var b: int = v[randi() % v.size()]; _de[i] = a; _vers[i] = b; var p := _point(a, b, i, b); var q := _point(b, a, i, b, -1.0); pos[i] = p.lerp(q, randf()); pos[i].y = ville.hauteur(pos[i].x, pos[i].z); but[i] = p; etat[i] = CALME; _cap[i] = randf() * TAU
	_anime(i, MARCHE if marche else (IDLE if randf() < .5 else IDLE_B)); _vite[i] = randf_range(1.0, 1.45) if marche else 0.0
## Point visé en arrivant au noeud b depuis a, écarté de l'axe vers le trottoir (en fuite : n'importe où sur la chaussée).
func _point(a: int, b: int, i: int, c: int, s := 1.0) -> Vector3:
	var p := noeuds[c]; var d := noeuds[b] - noeuds[a]; var l: Array = liens.get(Vector2i(mini(a, b), maxi(a, b)), [2.0, 1.0]); var k: float
	if etat[i] == COURT: k = _cote[i] * (l[0] + l[1] * .7)
	else: k = signf(_cote[i]) * (l[0] + l[1] * (.25 + .5 * absf(_cote[i])))
	if ville.sur_pont(p.x, p.z) >= 0.0: k = clampf(k, -6.6, 6.6)
	var t := Vector3(-d.z, 0, d.x).normalized() * k * s; return p + t
func _anime(i: int, a: int) -> void: if _anim[i] != a: _anim[i] = a; _ph[i] = randf() if _pi[a].y > 0.5 and a != SURSAUT else 0.0

## Chaque image : les proches (listes _pres_l) en entier, et un quart des autres. Les lointains sont dessinés d'un tampon renouvelé en quatre images ;
## entre-temps le shader prolonge leur pas (vitesse et heure d'écriture dans INSTANCE_CUSTOM), le mouvement reste continu.
func _process(dt: float) -> void:
	if not ville.pret: return
	_im += 1; var oeil: Vector3 = ville.vue_o; var dir: Vector3 = ville.vue_d; var po: Vector3 = PORTEE[ville.niveau_q] / ville.vue_z; var h: Vector3 = ville.cible.global_position if is_instance_valid(ville.cible) else Vector3(1e6, 0, 0); var ta: float = ville.vue_t
	var p2 := Vector3(po.x * po.x, po.y * po.y, po.z * po.z); var tour := _im & 3; _dts[tour] = dt; var d4: float = _dts[0] + _dts[1] + _dts[2] + _dts[3]; _heure = fmod(ville.temps, 1000.0); _mat.set_shader_parameter("horloge", _heure); _ombres.vide()
	for c in _nb: c[0] = 0; c[1] = 0
	if _im % 20 == 0: for k in range(_alarmes.size() - 1, -1, -1): if _alarmes[k][2] < ville.temps: _alarmes.remove_at(k)
	var l := PackedInt32Array(); var viv := 0; var dp := (po.y + 3.0) * (po.y + 3.0)
	for i in range(tour, n, 4):
		var e := etat[i]
		if e == LIBRE: continue
		viv += 1
		if e == VOL or e == AIR: continue
		var v := pos[i] - oeil; var d := v.length_squared()
		if d < dp: l.append(i); continue
		_avance(i, d4, h, false)
		if d > p2.z or etat[i] == LIBRE: continue
		var k := v.dot(dir)
		if k < 0.0 or d - k * k > (k * ta * 1.15 + 6.0) * (k * ta * 1.15 + 6.0): continue
		var c := cos(_cap[i]); var s := sin(_cap[i]); var p := pos[i]; var a := _anim[i]; dessine(_corps[i], 2, p, c, s, _teinte[i], a, _ph[i], _vite[i] if a == MARCHE or a == COURSE or a == PANIQUE else 1.0)
		if d < 22000.0: _omb.append_array([c, 0, s, p.x, 0, 1, 0, p.y, -s, 0, c, p.z, .24, .22, 1.6, 1.0])
	_pres_l[tour] = l; _viv[tour] = viv; vivants = _viv[0] + _viv[1] + _viv[2] + _viv[3]
	for q in 4:
		for i in _pres_l[q]:
			var e := etat[i]
			if e == LIBRE or e >= VOL and e != TOMBE: continue
			var v := pos[i] - oeil; var d := v.length_squared(); _avance(i, dt, h, d < 900.0); var k := v.dot(dir)
			if k < -2.0 or d > 25.0 and d - k * k > (maxf(k, 0.0) * ta + 2.0) * (maxf(k, 0.0) * ta + 2.0): continue
			var c := cos(_cap[i]); var s := sin(_cap[i]); dessine(_corps[i], 0 if d < p2.x else 1, pos[i], c, s, _teinte[i], _anim[i], _ph[i]); _ombres.ajoute(pos[i], c, s, .24, .20 if _anim[i] != CHUTE else .7, 1.6 if _anim[i] != CHUTE else .2)
	for i: int in _vols.keys(): _vole(i, dt)
	for i: int in _airs.keys():
		if etat[i] == AIR: _tombe_air(i, dt); dessine(_corps[i], 1, pos[i], cos(_cap[i]), sin(_cap[i]), _teinte[i], _anim[i], _ph[i])
	if ville.armee: ville.armee.troupe(self, oeil, dir, p2)
	for c in 13:
		for e in (3 if tour == 3 else 2):
			var k: int = _nb[c][e]; var mi: MultiMeshInstance3D = _mm[c][e]; mi.visible = k > 0
			if k > 0: mi.multimesh.visible_instance_count = k; mi.multimesh.buffer = _buf[c][e]
		if tour == 3: _nb[c][2] = 0
	if tour == 3: _omb_v = _omb; _omb = PackedFloat32Array()
	_ombres.colle(_omb_v); _ombres.pose(); _suit_chapeaux(dt); _relance -= dt
	if _relance < 0.0: _relance = 1.4; _sorties(h)
## Ajoute une silhouette au tampon de l'image en cours. Sert aussi à l'armée.
func dessine(corps: int, etage: int, p: Vector3, c: float, s: float, te: Color, an: int, ph: float, vite := 0.0) -> void:
	var k: int = _nb[corps][etage]
	if k >= PLACES_MM[etage] and etage < 1: etage += 1; k = _nb[corps][etage]
	if k >= PLACES_MM[etage]: return
	_nb[corps][etage] = k + 1; var o := k * 20; var b: PackedFloat32Array = _buf[corps][etage]
	b[o] = c; b[o + 1] = 0.0; b[o + 2] = s; b[o + 3] = p.x; b[o + 4] = 0.0; b[o + 5] = 1.0; b[o + 6] = 0.0; b[o + 7] = p.y; b[o + 8] = -s; b[o + 9] = 0.0; b[o + 10] = c; b[o + 11] = p.z; b[o + 12] = te.r; b[o + 13] = te.g; b[o + 14] = te.b; b[o + 15] = 1.0; b[o + 16] = an; b[o + 17] = ph; b[o + 18] = vite; b[o + 19] = _heure
func _dessine_x(corps: int, x: Transform3D, te: Color, an: int, ph: float) -> void:
	var k: int = _nb[corps][1]
	if k >= PLACES_MM[1]: return
	_nb[corps][1] = k + 1; var o := k * 20; var b: PackedFloat32Array = _buf[corps][1]
	for r in 3: b[o + r * 4] = x.basis.x[r]; b[o + r * 4 + 1] = x.basis.y[r]; b[o + r * 4 + 2] = x.basis.z[r]; b[o + r * 4 + 3] = x.origin[r]
	b[o + 12] = te.r; b[o + 13] = te.g; b[o + 14] = te.b; b[o + 15] = 1.0; b[o + 16] = an; b[o + 17] = ph; b[o + 18] = 0.0

# --- Conduite
func _avance(i: int, dt: float, h: Vector3, pres: bool) -> void:
	_min[i] -= dt; var a := _anim[i]; var pi_: Vector2 = _pi[a]
	if pi_.y > .5: _ph[i] = fposmod(_ph[i] + dt / pi_.x * (_vite[i] / 1.26 if a == MARCHE else (_vite[i] / 3.6 if a == COURSE or a == PANIQUE else 1.0)), 1.0)
	else: _ph[i] = minf(_ph[i] + dt / pi_.x, 1.0)
	if _min[i] < 0.0: _pense(i, h)
	if etat[i] == LIBRE: return
	if a == MARCHE or a == COURSE or a == PANIQUE:
		var v := but[i] - pos[i]; var y := v.y; v.y = 0.0; var d := v.length(); var pas := _vite[i] * dt
		if d < pas + .5:
			if etat[i] == ENTRE: _dedans[_maison[i]] = _dedans.get(_maison[i], 0) + 1; etat[i] = LIBRE; return
			_noeud(i, h)
		else: v /= d; pos[i] += v * pas; pos[i].y = ville.hauteur(pos[i].x, pos[i].z) if pres else pos[i].y + y * minf(pas / d, 1.0); _cap[i] = lerp_angle(_cap[i], atan2(-v.x, -v.z), minf(dt * 9.0, 1.0))
	elif etat[i] == REGARDE or etat[i] == VU: _cap[i] = lerp_angle(_cap[i], atan2(pos[i].x - h.x, pos[i].z - h.z), minf(dt * 7.0, 1.0))
## Au carrefour : au hasard quand tout va bien, au plus loin de la poule sinon.
func _noeud(i: int, h: Vector3) -> void:
	var a := _vers[i]; var v := voisins[a]; var m := v[0]; var s := -1e9
	for k in v:
		var q := randf() * (.5 if etat[i] == COURT else 1.0) - (.7 if k == _de[i] else 0.0)
		if etat[i] == COURT: q += (noeuds[k].distance_to(h) - noeuds[a].distance_to(h)) / maxf(noeuds[k].distance_to(noeuds[a]), 1.0)
		if voisins[k].size() < 2: q -= .4
		if absf(noeuds[k].x) > 425.0 or noeuds[k].z > 610.0: q -= 1.5
		if q > s: s = q; m = k
	_de[i] = a; _vers[i] = m; but[i] = _point(a, m, i, m)
func portee_peur() -> float: return minf(7.0 + ville.taille * 3.4, 150.0)
func _pense(i: int, h: Vector3) -> void:
	var d := Vector2(pos[i].x - h.x, pos[i].z - h.z).length(); var peur := portee_peur(); var danger := false
	for a in _alarmes: if pos[i].distance_to(a[0]) < a[1]: danger = true; break
	_min[i] = randf_range(.3, .6)
	match etat[i]:
		CALME:
			if danger or d < peur * (.7 + .5 * _nerf[i]): etat[i] = VU; _anime(i, SURSAUT if danger or ville.taille > 1.8 else OEIL); _vite[i] = 0.0; _min[i] = randf_range(.35, 1.1); return
			if _vite[i] == 0.0 and randf() < .02: _vite[i] = 1.2; _anime(i, MARCHE)
		VU:
			if not danger and ville.taille < 2.2 and d > 3.0 + _nerf[i] * 3.0: etat[i] = REGARDE; _anime(i, OEIL)      # une si petite poule : on s'étonne d'abord
			elif _nerf[i] > .90 and d < peur: etat[i] = FIGE; _anime(i, BLOTTI if randf() < .6 else CRIE); _min[i] = randf_range(1.5, 4.0)
			else: _fuit(i, h)
		REGARDE:
			if danger or d < 2.6 + _nerf[i] * 2.5: _fuit(i, h)
			elif d > peur * 1.6: _calme(i)
		FIGE: _fuit(i, h)
		COURT:
			if d < 45.0 and but[i].distance_to(h) < pos[i].distance_to(h) - 1.0 and noeuds[_de[i]].distance_to(h) > noeuds[_vers[i]].distance_to(h): var x := _de[i]; _de[i] = _vers[i]; _vers[i] = x; but[i] = _point(_de[i], x, i, x)
			if d > peur * 2.0 + 25.0 and not danger and randf() < .12: _calme(i)
			elif d > ville.taille * 1.5 + 5.0 and randf() < .05: _rentre(i)
		TOMBE: _fuit(i, h)
func _calme(i: int) -> void: etat[i] = CALME; _vite[i] = randf_range(1.2, 1.6); _anime(i, MARCHE)
func _fuit(i: int, h: Vector3) -> void:
	etat[i] = COURT; _vite[i] = randf_range(3.0, 4.6) * (1.0 + minf(ville.taille, 40.0) * .010); _anime(i, PANIQUE if randf() < .6 else COURSE); _cote[i] = randf_range(-1, 1); _min[i] = randf_range(.4, .8)
	if noeuds[_de[i]].distance_to(h) > noeuds[_vers[i]].distance_to(h): var x := _de[i]; _de[i] = _vers[i]; _vers[i] = x
	but[i] = _point(_de[i], _vers[i], i, _vers[i])
## Se réfugie dans une maison toute proche ; il en ressortira si elle tombe.
func _rentre(i: int) -> void:
	for k in ville.bati.autour(pos[i], 8.0):
		var b: Vector3 = ville.bati._bord(k, pos[i])
		if Vector2(b.x - pos[i].x, b.z - pos[i].z).length() < 8.0: etat[i] = ENTRE; _maison[i] = k; but[i] = Vector3(b.x, pos[i].y, b.z); return
func alarme(p: Vector3, r: float, duree := 2.0) -> void: _alarmes.append([p, r, ville.temps + duree]); if _alarmes.size() > 8: _alarmes.pop_front()
func _libre() -> int:
	for k in 24: var i := randi() % n; if etat[i] == LIBRE: return i
	return -1
func _surgit(p: Vector3, vers: int, h: Vector3) -> bool:
	var i := _libre()
	if i < 0: return false
	_nait(i, vers, vers, true); pos[i] = Vector3(p.x, ville.hauteur(p.x, p.z), p.z); _fuit(i, h); return true
## Un bâtiment tombe : ceux qui s'y trouvaient sortent en courant.
func evacue(k: int, c: Vector3, r: float) -> void:
	alarme(c, r + 45.0, 3.0); var h: Vector3 = ville.cible.global_position if is_instance_valid(ville.cible) else c; var m := _pres(c); var b: Vector3 = ville.bati._bord(k, noeuds[m])
	for q in mini(9, 2 + randi() % 4 + int(_dedans.get(k, 0))): _surgit(b.lerp(noeuds[m], randf_range(.1, .5)) + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), m, h)
	_dedans.erase(k)
## Tant qu'il reste des maisons debout autour d'elle, des gens en sortent : la rue ne se vide jamais d'un coup.
func _sorties(h: Vector3) -> void:
	var c := 0; var r := 30.0 + minf(ville.taille, 40.0) * 2.0
	for i in n: if etat[i] != LIBRE and pos[i].distance_squared_to(h) < r * r: c += 1
	if c > 14: return
	var l: PackedInt32Array = ville.bati.autour(h, r)
	if l.is_empty(): return
	for q in 2:
		var k := l[randi() % l.size()]; var m := _pres(ville.bati.centre[k]); var b: Vector3 = ville.bati._bord(k, noeuds[m])
		if b.distance_to(h) > 6.0 + ville.taille: _surgit(b, m, h)

# --- Ce que la poule leur fait
func mange(p: Vector3, r: float, force: float, bouche: Callable, c: Dictionary) -> void:
	if force < 1.1: return
	var q := 0
	for i in n:
		if etat[i] == LIBRE or etat[i] == VOL: continue
		var v := pos[i] + Vector3.UP * .8 - p
		if v.length_squared() > (r + .4) * (r + .4): continue
		_vols[i] = [pos[i], 0.0, clampf(.26 + v.length() * .02 + q * .02, .26, .8), bouche, Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()]; etat[i] = VOL; _anime(i, PANIQUE); _airs.erase(i); q += 1
		if randf() < .16: _perd_chapeau(pos[i] + Vector3.UP * 1.6)
	c["gens"] += q
	if q > 0: alarme(p, 16.0 + ville.taille * 3.0)
func _vole(i: int, dt: float) -> void:
	var v: Array = _vols[i]; v[1] += dt / v[2]; var t: float = v[1]; var b: Vector3 = v[3].call() if (v[3] as Callable).is_valid() else v[0]
	if t >= 1.0: etat[i] = LIBRE; _vols.erase(i); ville.avale.emit("gens", b); return
	_dessine_x(_corps[i], courbe(v[0], b, t, 1.7, v[4], .9), _teinte[i], PANIQUE, fposmod(t * 2.0, 1.0))
## Trajet commun à tout ce qui est aspiré : on décolle, on tournoie, on rapetisse à l'approche du bec.
static func courbe(a: Vector3, b: Vector3, t: float, haut: float, axe: Vector3, milieu: float) -> Transform3D:
	var e := t * t * (1.6 - .6 * t); var p := a.lerp(b, e) + Vector3.UP * sin(PI * t) * (.3 + a.distance_to(b) * .10); var k := 1.0 - .55 * smoothstep(.65, 1.0, t); var ba := Basis(axe, t * t * 7.0).scaled(Vector3.ONE * k); return Transform3D(ba, p + Vector3.UP * milieu * (1.0 - e) - ba * Vector3(0, haut * .5, 0))
func ecrase(p: Vector3, r: float, force: float, _c: Dictionary) -> void:
	alarme(p, 10.0 + r * 3.0)
	if force < 1.5: return
	for i in n:
		if etat[i] == LIBRE or etat[i] >= VOL or pos[i].distance_squared_to(p) > r * r * 1.7: continue
		var d := pos[i] - p; d.y = 0; _lance(i, d.normalized() * randf_range(2, 4) + Vector3.UP * randf_range(1.5, 3.5))
func _lance(i: int, v: Vector3) -> void: etat[i] = AIR; _airs[i] = v; _anime(i, CHUTE); _vite[i] = 0.0; _cap[i] = atan2(v.x, v.z)
func _tombe_air(i: int, dt: float) -> void:
	var v: Vector3 = _airs.get(i, Vector3.ZERO); v.y -= 12.0 * dt; pos[i] += v * dt; _ph[i] = minf(_ph[i] + dt * .8, 1.0); _airs[i] = v; var y: float = ville.hauteur(pos[i].x, pos[i].z)
	if pos[i].y < y and v.y < 0.0: pos[i].y = y; etat[i] = TOMBE; _min[i] = randf_range(1.2, 3.0); _airs.erase(i)
func souffle(p: Vector3, dir: Vector3, r: float, force: float) -> void:
	var u := dir.normalized(); alarme(p, r * 1.6)
	for i in n:
		if etat[i] == LIBRE or etat[i] >= VOL: continue
		var v := pos[i] - p; var d := v.length()
		if d < r and v.dot(u) > d * .45: _lance(i, u * lerpf(6.0, 2.0, d / r) * clampf(force * .4, .6, 3.0) + Vector3(randf_range(-1, 1), randf_range(2.5, 5.0), randf_range(-1, 1)))
func cri(p: Vector3, r: float) -> void:
	alarme(p, r * 1.4, 2.5)
	for i in n: if etat[i] == CALME or etat[i] == REGARDE: if pos[i].distance_to(p) < r: _min[i] = pos[i].distance_to(p) / 90.0
func proche(p: Vector3, force: float, _g: String):
	if force < 1.1: return null
	var m := -1; var d := 1e18
	for i in n:
		if etat[i] == LIBRE or etat[i] >= VOL: continue
		var e := pos[i].distance_squared_to(p)
		if e < d: d = e; m = i
	return null if m < 0 else pos[m]

# --- Chapeaux qui restent
func _chapeaux() -> void:
	var pr := [[.02, .13], [.075, .125], [.092, .10], [.098, .03], [.10, .022], [.155, .012], [.16, .004], [.10, 0.0]]; var v := PackedVector3Array(); var no := PackedVector3Array(); var ix := PackedInt32Array(); var co := PackedColorArray()
	for j in pr.size():
		for i in 13: var t := TAU * i / 12; v.append(Vector3(pr[j][0] * cos(t), pr[j][1], pr[j][0] * sin(t) * 1.15)); no.append(Vector3(cos(t) * (.3 if j in [0, 1, 5, 6] else 1.0), .6, sin(t) * (.3 if j in [0, 1, 5, 6] else 1.0)).normalized()); co.append(Color(.3, .3, .3) if j == 3 or j == 4 else Color.WHITE)
	for j in pr.size() - 1:
		for i in 12: var p := j * 13 + i; ix.append_array([p, p + 13, p + 1, p + 1, p + 13, p + 14])
	var t := []; t.resize(Mesh.ARRAY_MAX); t[Mesh.ARRAY_VERTEX] = v; t[Mesh.ARRAY_NORMAL] = no; t[Mesh.ARRAY_COLOR] = co; t[Mesh.ARRAY_INDEX] = ix; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	_chap = MultiMesh.new(); _chap.transform_format = MultiMesh.TRANSFORM_3D; _chap.use_colors = true; _chap.mesh = am; _chap.instance_count = 24; _chap.visible_instance_count = 0; var mi := MultiMeshInstance3D.new(); mi.multimesh = _chap; mi.material_override = ville.matiere("uni"); mi.custom_aabb = AABB(Vector3(-700, -20, -700), Vector3(1400, 300, 1400)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
func _perd_chapeau(p: Vector3) -> void:
	var k := _nchap % 24; _nchap += 1; _chap.visible_instance_count = mini(_nchap, 24); _chap.set_instance_color(k, [Color(.16, .12, .09), Color(.10, .10, .12), Color(.42, .36, .26), Color(.24, .22, .20)][randi() % 4]); _chaps.append([k, p, Vector3(randf_range(-1.5, 1.5), 2.6, randf_range(-1.5, 1.5)), randf() * TAU])
func _suit_chapeaux(dt: float) -> void:
	for q in range(_chaps.size() - 1, -1, -1):
		var c: Array = _chaps[q]; c[2] += Vector3(0, -7.0 * dt, 0); c[1] += c[2] * dt; c[3] += dt * 5.0; var y: float = ville.hauteur(c[1].x, c[1].z); var pose: bool = c[1].y <= y
		if pose: c[1].y = y
		_chap.set_instance_transform(c[0], Transform3D(Basis.from_euler(Vector3(0.0 if pose else sin(c[3]) * .7, c[3], 0)), c[1]))
		if pose: _chaps.remove_at(q)
