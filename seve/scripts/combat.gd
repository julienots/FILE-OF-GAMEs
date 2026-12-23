class_name Combat extends Node3D
## Le match : règles, tirs, zones, gouttes, arbres. Tourne aussi sans image pour l'équilibrage.

signal fini(r: Dictionary)
signal annonce(txt: String, sous: String, couleur: Color)
signal evenement(nom: String, info: Dictionary)

class Tir extends RefCounted:
	var genre: String; var pos: Vector2; var dir: Vector2; var v: float; var reste: float; var portee: float; var r: float
	var degats: float; var equipe: int; var de: Acteur; var touches: Array = []; var h := 0.9; var age := 0.0; var bonus := 0.0
	var depuis: Vector2; var but: Vector2; var duree := 0.0; var perce := false; var tour := 0.0; var est_super := false; var mort := false; var arbre := false

class Zone extends RefCounted:
	var genre: String; var pos: Vector2; var r: float; var duree: float; var age := 0.0; var degats: float; var tic := 0.0; var pas := 0.5; var equipe: int; var de: Acteur; var vue: Node3D; var est_super := false

class Goutte extends RefCounted:
	var pos: Vector2; var h := 0.4; var vit: Vector2; var vh := 0.0; var age := 0.0; var vers: Acteur; var arbre := -1; var t := 0.0; var de: Vector3; var sol := false; var interdit: Acteur; var interdit_t := 0.0; var valeur := 1

var regle: Dictionary
var mode := "floraison"
var visuel := true
var arene: Arene
var fx: FX
var acteurs: Array[Acteur] = []
var joueur: Acteur
var tirs: Array[Tir] = []
var zones: Array[Zone] = []
var gouttes: Array[Goutte] = []
var cosses: Array = [] ## {pos, t, noeud}
var score: Array[int] = [0, 0]
var stades: Array[int] = [0, 0]
var fissure: Array[float] = [0.0, 0.0]
var temps := 180.0
var duree := 180.0
var objectif := 55
var ecoule := 0.0
var t_source := 1.5
var phase := "intro" ## intro, jeu, fin
var gagnant := -2
var _inverse := false
var crue := false
var derniere := false
var difficulte := 0.4
var astar := AStarGrid2D.new()
const PAS := 0.5
var rng := RandomNumberGenerator.new()
var lent_visuel := 0.0
var fini_t := 0.0
# Nuit blanche
var vague := 0
var vagues_max := 0
var t_vague := 0.0
var a_venir: Array = []
var chene_pv := 1.0
var chene_max := 1.0
var points := 0
var boss: Acteur
var verse := 0
var dix := false

func prepare(r: Dictionary) -> void:
	regle = r
	mode = r.get("mode", "floraison")
	visuel = r.get("visuel", true)
	difficulte = r.get("difficulte", 0.4)
	duree = r.get("duree", 180.0)
	temps = duree
	objectif = r.get("objectif", Donnees.SEUILS[4])
	vagues_max = r.get("vagues", 0)
	if r.has("graine"): rng.seed = r.graine
	else: rng.randomize()
	arene = Arene.creer(r.arene)
	add_child(arene)
	if visuel:
		fx = FX.new()
		add_child(fx)
		fx.prepare(self)
	_grille()
	for p: Vector3 in arene.cosses:
		var d := {"pos": Vector2(p.x, p.z), "t": 0.0, "noeud": null}
		if visuel:
			d.noeud = Arene.modele("cosse")
			add_child(d.noeud)
			d.noeud.position = p
			d.noeud.rotation.y = rng.randf() * TAU
		cosses.append(d)
	for e in 2:
		var l: Array = r.equipes[e] if r.equipes.size() > e else []
		for i in l.size():
			var q: Vector3 = arene.departs[e][i % arene.departs[e].size()]
			var a := ajoute(l[i].id, e, l[i], Vector2(q.x, q.z))
			if a.humain: joueur = a
			if not a.humain: a.ia = IA.new(a, i, l[i].get("adresse", difficulte))
	var av: Array = r.get("avance", [0, 0])
	for e in 2:
		if av[e] > 0: _score(e, av[e], true)
	if mode != "floraison":
		chene_max = 22000.0
		chene_pv = chene_max
		if visuel: arene.pousse(0, 3, 0.5)
		t_vague = 4.0
	if mode == "final":
		boss = ajoute("grand_sec", 1, {"vie": 1.0}, Vector2(arene.source.x + 6.0, arene.source.z))
		boss.ia = IASec.new(boss)
		vagues_max = 0
	if joueur == null and acteurs.size(): joueur = acteurs[0]
	if not visuel: phase = "jeu"

func ajoute(id: String, e: int, fiche: Dictionary, p: Vector2) -> Acteur:
	var a := Acteur.new()
	add_child(a)
	a.prepare(self, id, e, fiche, p)
	acteurs.append(a)
	return a

func _grille() -> void:
	var t := arene.taille
	astar.region = Rect2i(0, 0, int(ceil(t.x / PAS)), int(ceil(t.y / PAS)))
	astar.cell_size = Vector2(PAS, PAS)
	astar.offset = -t / 2 + Vector2(PAS, PAS) / 2
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for y in astar.region.size.y:
		for x in astar.region.size.x:
			var i := Vector2i(x, y)
			var p := astar.get_point_position(i)
			var m := minf(arene.mur(p), arene.eau(p))
			if m < 0.5: astar.set_point_solid(i, true)
			elif m < 0.95: astar.set_point_weight_scale(i, 1.7)

func case(p: Vector2) -> Vector2i:
	var i := Vector2i(((p - astar.offset) / PAS).round())
	i = i.clamp(Vector2i.ZERO, astar.region.size - Vector2i.ONE)
	if not astar.is_point_solid(i): return i
	for r in range(1, 7):
		var mieux := Vector2i(-1, -1)
		var dm := 1e9
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) != r: continue
				var j := i + Vector2i(x, y)
				if astar.is_in_boundsv(j) and not astar.is_point_solid(j):
					var d := astar.get_point_position(j).distance_squared_to(p)
					if d < dm: dm = d; mieux = j
		if mieux.x >= 0: return mieux
	return i

func chemin(a: Vector2, b: Vector2) -> PackedVector2Array:
	return astar.get_point_path(case(a), case(b), true)

func libre(p: Vector2) -> Vector2:
	return astar.get_point_position(case(p))

## Déplace un disque en glissant le long des obstacles.
func glisse(p: Vector2, d: Vector2, r: float, vole := false) -> Vector2:
	var n := maxi(1, int(ceil(d.length() / 0.22)))
	for i in n:
		p += d / n
		for k in 3:
			var ok := true
			var m := arene.mur(p)
			if m < r:
				p += _pente(arene.mur, p) * (r - m + 0.002)
				ok = false
			if not vole:
				var e := arene.eau(p)
				if e < r * 0.75:
					p += _pente(arene.eau, p) * (r * 0.75 - e + 0.002)
					ok = false
			if ok: break
	return p

func _pente(f: Callable, p: Vector2) -> Vector2:
	var h := 0.12
	var g := Vector2(f.call(p + Vector2(h, 0)) - f.call(p - Vector2(h, 0)), f.call(p + Vector2(0, h)) - f.call(p - Vector2(0, h)))
	if g.length() < 1e-4: return (-p).normalized()
	return g.normalized()

## Ligne de tir dégagée ?
func vue(a: Vector2, b: Vector2, marge := 0.12) -> bool:
	var d := b - a
	var l := d.length()
	if l < 0.3: return true
	d /= l
	var t := 0.3
	while t < l - 0.3:
		var m := arene.mur(a + d * t)
		if m < marge: return false
		t += clampf(m * 0.8, 0.25, 1.5)
	return true

func arbre2(e: int) -> Vector2:
	var p: Vector3 = arene.arbres[mini(e, arene.arbres.size() - 1)]
	return Vector2(p.x, p.z)

func ennemis(e: int) -> Array[Acteur]:
	var l: Array[Acteur] = []
	for a in acteurs:
		if a.equipe != e and a.vivant: l.append(a)
	return l

func visible_pour(a: Acteur, e: int) -> bool:
	return a.equipe == e or not a.cache

# ------------------------------------------------------------ boucle

func _process(dt: float) -> void:
	if arene == null or not visuel: return
	dt = minf(dt, 0.1)
	if lent_visuel > 0.0:
		lent_visuel -= dt
		dt *= 0.3
	var n := maxi(1, int(ceil(dt / 0.034)))
	for i in n: avancer(dt / n)
	for a in acteurs: a.montre(dt)
	var pieds := PackedVector3Array()
	for a in acteurs:
		if a.vivant and a.voile > 0.02: pieds.append(a.p3())
	arene.pietiner(pieds)
	fx.suit(dt)

func avancer(dt: float) -> void:
	if phase == "intro": return
	ecoule += dt
	if phase == "fin":
		for a in acteurs: a.vit = a.vit.move_toward(Vector2.ZERO, dt * 20.0)
		_gouttes(dt)
		return
	_regles(dt)
	if phase != "jeu": return
	_caches()
	# l'ordre s'inverse à chaque pas : aucune équipe ne joue toujours la première
	var ordre := acteurs.duplicate()
	_inverse = not _inverse
	if _inverse: ordre.reverse()
	for a: Acteur in ordre:
		if a.vivant and a.ia and not (a.humain and a.actes.has("jamais")) and a.etourdi <= 0.0: a.ia.pense(dt)
		if is_instance_valid(a): a.avancer(dt)
	_separe()
	_tirs(dt)
	_zones(dt)
	_gouttes(dt)
	_cosses(dt)
	if phase == "jeu": _arbres(dt)
	for i in range(acteurs.size() - 1, -1, -1):
		var a := acteurs[i]
		if not a.vivant and (a.sec or a.fixe) and a != boss:
			a.t_retour += dt
			if a.t_retour > (1.8 if visuel else 0.0):
				acteurs.remove_at(i)
				a.queue_free()

func _caches() -> void:
	for a in acteurs:
		var avant := a.cache
		a.cache = false
		if a.sec or a.fixe or not a.vivant: continue
		if a.actes.get("sous_terre", false):
			a.cache = true
			continue
		if a.revele > 0.0 or a.gouttes >= 5 or not arene.herbe(a.pos): continue
		var pres := false
		for b in acteurs:
			if b.equipe != a.equipe and b.vivant and b.pos.distance_squared_to(a.pos) < 5.3:
				pres = true
				break
		a.cache = not pres
		if a.cache != avant and a.humain: evenement.emit("cache", {})

func _separe() -> void:
	for i in acteurs.size():
		var a := acteurs[i]
		if not a.vivant or a.hauteur > 0.6 or a.actes.get("sous_terre", false): continue
		for j in range(i + 1, acteurs.size()):
			var b := acteurs[j]
			if not b.vivant or b.hauteur > 0.6 or b.actes.get("sous_terre", false): continue
			var d := b.pos - a.pos
			var m := (a.rayon + b.rayon) * 0.85
			var l := d.length()
			if l >= m: continue
			if l < 0.001: d = Vector2.from_angle(rng.randf() * TAU); l = 1.0
			var q := d / l * (m - l) * 0.35
			var fa := 0.0 if a.fixe else (0.25 if a.rayon > b.rayon * 1.3 else 1.0)
			var fb := 0.0 if b.fixe else (0.25 if b.rayon > a.rayon * 1.3 else 1.0)
			a.pos = glisse(a.pos, -q * fa, a.rayon * 0.9)
			b.pos = glisse(b.pos, q * fb, b.rayon * 0.9)

func _regles(dt: float) -> void:
	if mode == "floraison":
		if not derniere: temps -= dt
		if temps <= 60.0 and not crue and duree > 70.0:
			crue = true
			annonce.emit("La Crue !", "La source déborde", Donnees.SEVE)
			son("crue")
		if temps <= 10.0 and not dix and not derniere:
			dix = true
			son("dix_secondes")
		if temps <= 0.0 and not derniere:
			temps = 0.0
			if score[0] == score[1]:
				derniere = true
				annonce.emit("Dernière goutte", "Le prochain dépôt gagne", Donnees.SEVE)
				son("crue")
			else: termine(0 if score[0] > score[1] else 1)
	elif mode == "nuit": _nuit(dt)
	elif mode == "final":
		temps -= dt
		if temps <= 0.0: termine(1)
	elif mode == "entrainement": pass
	# source
	if mode == "nuit": return
	t_source -= dt
	if t_source <= 0.0:
		var sol := 0
		for g in gouttes:
			if g.vers == null and g.arbre < 0: sol += 1
		t_source = (1.4 if crue else 2.2) / float(regle.get("source", 1.0))
		if sol < 14:
			if visuel:
				arene.jet()
				son("source_jet", arene.source, -4.0)
			var s := Vector2(arene.source.x, arene.source.z)
			var a := rng.randf() * TAU
			lache(s + Vector2.from_angle(a) * 0.8, 1, Vector2.from_angle(a) * rng.randf_range(2.2, 4.6), 1.6, 7.0)

func _nuit(dt: float) -> void:
	t_vague -= dt
	if a_venir.size() > 0:
		if t_vague <= 0.0:
			t_vague = maxf(0.45, 1.25 - vague * 0.05)
			_entre(a_venir.pop_front())
		return
	var reste := 0
	for a in acteurs:
		if a.sec and a.vivant: reste += 1
	if reste > 0:
		if vague > 0: t_vague = 5.0
		return
	if vague > 0 and t_vague > 4.9:
		evenement.emit("vague_finie", {"n": vague})
		if vagues_max > 0 and vague >= vagues_max:
			termine(0)
			return
		chene_pv = minf(chene_max, chene_pv + chene_max * 0.05)
		t_vague = 4.8
	if t_vague <= 0.0: _vague()

func _vague() -> void:
	vague += 1
	var n := vague
	var l: Array = []
	for i in 5 + n * 2 + n / 3: l.append("sec_rampant")
	for i in maxi(0, n - 1): l.append("sec_cracheur")
	for i in maxi(0, (n - 1) / 2): l.append("sec_colosse")
	l.shuffle()
	var gros: bool = n % 5 == 0 and (vagues_max == 0 or regle.get("boss", false))
	if gros:
		l = l.slice(0, 6 + n / 2)
		l.insert(2, "grand_sec")
	a_venir = l.slice(0, 26)
	t_vague = 0.5
	annonce.emit("Vague %d" % n, "Le Grand Sec arrive" if gros else "", Color("ff9a3c"))
	son("vague")

func _entre(id: String) -> void:
	var l := arene.entrees
	if l.is_empty(): l = [Vector3(arene.taille.x / 2 - 2, 0, 0)] as Array[Vector3]
	var q: Vector3 = l[rng.randi() % l.size()]
	var p := libre(Vector2(q.x, q.z) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)))
	var k := 1.0 + 0.15 * (vague - 1)
	var f := {"vie": k * (0.75 + 0.5 * difficulte), "force": (1.0 + 0.09 * (vague - 1)) * (0.75 + 0.7 * difficulte)}
	if id == "grand_sec": f.vie *= 0.62 + 0.1 * (vague / 5)
	var a := ajoute(id, 1, f, p)
	a.ia = IASec.new(a)
	a.anim("apparition")
	a.etourdi = 0.6
	if id == "grand_sec":
		boss = a
		son("grand_sec_cri", a.p3())
		if visuel: fx.secoue(0.5)
	elif rng.randf() < 0.4: son(id + "_cri", a.p3(), -4.0)

# ------------------------------------------------------------ attaques

func attaque(a: Acteur, dir: Vector2, dist := -1.0) -> bool:
	if not a.vivant or a.munitions < 1.0 or a.delai > 0.0 or a.etourdi > 0.0 or not a.actes.is_empty(): return false
	if dir.length() < 0.01: dir = Vector2(sin(a.regard), cos(a.regard))
	dir = dir.normalized()
	var s := a.s
	a.munitions -= 1.0
	a.regard = atan2(dir.x, dir.y)
	a.delai = 0.3 + (float(s.get("cadence", 0.0)) * (int(s.n) - 1))
	a.revele = 1.2
	a.calme = 0.0
	a.anim("tir")
	son(a.id + "_tir", a.p3(), -2.0 if a.humain else -7.0)
	if dist < 0.0: dist = s.portee
	dist = clampf(dist, 1.2, s.portee)
	match s.genre:
		"eventail":
			a.file.append([s.delai, func():
				for i in int(s.n):
					var k := (float(i) / (int(s.n) - 1) - 0.5) * float(s.ouverture)
					_tir(a, "braise", dir.rotated(k), s.v * rng.randf_range(0.94, 1.06), s.portee, s.r, s.degats)
				_eclair(a, dir)])
		"rafale":
			for i in int(s.n):
				a.file.append([s.delai + i * float(s.cadence), func():
					_tir(a, "epine", dir.rotated(rng.randf_range(-1, 1) * float(s.ouverture)), s.v, s.portee, s.r, s.degats)
					_eclair(a, dir)])
		"onde":
			for i in int(s.n):
				a.file.append([s.delai + i * float(s.cadence), func():
					_cone(a, dir, s.portee, s.ouverture, s.degats, 5.0)
					if visuel: fx.onde_poing(a.p3(0.8), dir, s.portee, a.couleur())])
		"balayage":
			a.file.append([s.delai, func():
				a.pousse += dir * 5.0
				_cone(a, dir, s.portee, float(s.ouverture) / 2, s.degats, 3.0)
				if visuel: fx.griffes(a, dir, s.portee, float(s.ouverture))])
		"cloche", "nuage":
			var g: String = "bulle" if s.genre == "cloche" else "spore"
			a.file.append([s.delai, func():
				var t := _tir(a, g, dir, s.v, dist, s.r, s.degats)
				t.depuis = a.pos
				t.but = a.pos + dir * dist
				t.duree = 0.28 + dist / float(s.v)
				_eclair(a, dir)])
		"plume":
			a.file.append([s.delai, func():
				var t := _tir(a, "plume", dir, s.v, s.portee, s.r, s.degats)
				t.bonus = s.bonus_loin
				_eclair(a, dir)])
		"rayon":
			a.file.append([s.delai, func():
				var t := _tir(a, "lueur", dir, s.v, s.portee, s.r, s.degats)
				t.perce = true
				_eclair(a, dir)])
	return true

func _tir(a: Acteur, g: String, dir: Vector2, v: float, portee: float, r: float, d: float) -> Tir:
	var t := Tir.new()
	t.genre = g; t.dir = dir; t.v = v; t.reste = portee; t.portee = portee; t.r = r; t.degats = d * _force(a); t.equipe = a.equipe; t.de = a
	t.pos = a.pos + dir * 0.45
	if arene.mur(t.pos) < 0.05: t.pos = a.pos
	t.tour = rng.randf() * TAU
	tirs.append(t)
	return t

func _force(a: Acteur) -> float:
	return a.degats_f * (1.12 if mode == "floraison" and stades[a.equipe] >= 3 else 1.0)

func _eclair(a: Acteur, dir: Vector2) -> void:
	if visuel: fx.eclair(a, dir)

func _cone(a: Acteur, dir: Vector2, portee: float, demi: float, d: float, recul: float) -> void:
	var n := 0
	for b in ennemis(a.equipe):
		var q := b.pos - a.pos
		var l := q.length()
		if l - b.rayon > portee or not b.ciblable(): continue
		if l > 0.7 and absf(dir.angle_to(q)) > demi + b.rayon / l * 0.6: continue
		if not vue(a.pos, b.pos, 0.02): continue
		blesse(b, d * _force(a), a)
		b.pousse += (q / maxf(l, 0.1)) * recul * (0.3 if b.rayon > 0.8 else 1.0)
		n += 1
	for k in 2:
		if k == a.equipe or mode != "floraison": continue
		var q := arbre2(k) - a.pos
		if q.length() < portee + 1.4 and absf(dir.angle_to(q)) < demi + 0.5: frappe_arbre(k, d * _force(a), a)
	for o in cosses:
		if o.t <= 0.0:
			var q: Vector2 = o.pos - a.pos
			if q.length() < portee + 0.4 and absf(dir.angle_to(q)) < demi + 0.3: casse(o, a)
	if n and visuel and a.humain: fx.secoue(0.12)

func _tirs(dt: float) -> void:
	for t in tirs:
		t.age += dt
		if t.duree > 0.0:
			var k := minf(1.0, t.age / t.duree)
			t.pos = t.depuis.lerp(t.but, k)
			t.h = 0.9 + sin(k * PI) * (1.6 + t.portee * 0.2) - 0.7 * k
			if k >= 1.0:
				t.mort = true
				_eclate(t)
			continue
		var d := t.v * dt
		var n := maxi(1, int(ceil(d / 0.35)))
		for i in n:
			t.pos += t.dir * d / n
			t.reste -= d / n
			if _touche(t) or t.reste <= 0.0:
				t.mort = true
				if t.reste <= 0.0 and visuel: fx.fin_tir(t)
				break
	var j := 0
	for i in tirs.size():
		if not tirs[i].mort:
			tirs[j] = tirs[i]
			j += 1
	tirs.resize(j)

func _touche(t: Tir) -> bool:
	for a in acteurs:
		if not a.vivant or t.touches.has(a): continue
		if a.equipe == t.equipe:
			if t.genre == "lueur" and a != t.de and a.pos.distance_to(t.pos) < a.rayon + t.r + 0.25 and not a.fixe:
				t.touches.append(a)
				soin(a, Donnees.HEROS.luce.soin * t.de.degats_f, t.de)
			continue
		if not a.ciblable() or a.hauteur > 1.2: continue
		if a.pos.distance_to(t.pos) > a.rayon + t.r: continue
		t.touches.append(a)
		if t.genre == "vent":
			blesse(a, t.degats, t.de, true)
			a.pousse = t.dir * (9.0 if a.rayon > 0.8 else 17.0)
			var n := (a.gouttes + 1) / 2
			if n > 0:
				a.gouttes -= n
				lache(a.pos, n, t.dir * 4.0, 0.8, 5.0, a)
			continue
		var d := t.degats
		if t.bonus > 0.0: d *= 1.0 + t.bonus * (1.0 - t.reste / t.portee)
		if visuel: fx.impact(t, a)
		blesse(a, d, t.de, t.est_super)
		return true
	if t.genre == "vent":
		for g in gouttes:
			if g.sol and g.pos.distance_to(t.pos) < t.r + 0.4: g.vit = t.dir * 7.0
	if mode == "floraison":
		var e := 1 - t.equipe
		if not t.arbre and t.pos.distance_to(arbre2(e)) < 1.75 + t.r:
			t.arbre = true
			frappe_arbre(e, t.degats, t.de, t.est_super)
			if visuel: fx.impact(t, null)
			return t.genre != "vent"
	for o in cosses:
		if o.t <= 0.0 and t.pos.distance_to(o.pos) < 0.6 + t.r:
			casse(o, t.de)
			return t.genre != "vent"
	if arene.mur(t.pos) < 0.03:
		if visuel:
			fx.impact(t, null)
			son("impact_mur", Vector3(t.pos.x, 0, t.pos.y), -10.0)
		return true
	return false

func _eclate(t: Tir) -> void:
	if t.genre == "spore":
		var z := zone("spores", t.but, t.r, 2.6, t.degats, t.de)
		z.pas = 0.5
		z.tic = 0.05
		son("impact", Vector3(t.but.x, 0, t.but.y), -8.0)
		_casse_zone(t.but, t.r, t.de)
		return
	if t.genre == "echarde":
		_souffle(t.but, t.r, t.degats, t.de, 2.0)
		if visuel: fx.eclate(t)
		return
	_souffle(t.but, t.r, t.degats, t.de, 4.0)
	son("explosion", Vector3(t.but.x, 0, t.but.y), -7.0)
	if visuel: fx.eclate(t)

## Dégâts en disque
func _souffle(p: Vector2, r: float, d: float, de: Acteur, recul: float, sup := false) -> int:
	var n := 0
	for a in ennemis(de.equipe):
		var q := a.pos - p
		if q.length() - a.rayon > r or not a.ciblable(): continue
		blesse(a, d, de, sup)
		a.pousse += q.normalized() * recul * (0.3 if a.rayon > 0.8 else 1.0)
		n += 1
	if mode == "floraison":
		var e := 1 - de.equipe
		if arbre2(e).distance_to(p) < r + 1.5: frappe_arbre(e, d, de, sup)
	_casse_zone(p, r, de)
	return n

func _casse_zone(p: Vector2, r: float, de: Acteur) -> void:
	for o in cosses:
		if o.t <= 0.0 and o.pos.distance_to(p) < r + 0.4: casse(o, de)

func zone(g: String, p: Vector2, r: float, dur: float, d: float, de: Acteur) -> Zone:
	var z := Zone.new()
	z.genre = g; z.pos = p; z.r = r; z.duree = dur; z.degats = d; z.equipe = de.equipe; z.de = de
	zones.append(z)
	if visuel: fx.zone(z)
	return z

func _zones(dt: float) -> void:
	for z in zones:
		z.age += dt
		z.tic -= dt
		if z.tic > 0.0: continue
		z.tic = z.pas
		for a in acteurs:
			if not a.vivant or a.pos.distance_to(z.pos) > z.r + a.rayon * 0.6: continue
			if z.genre == "halo":
				if a.equipe == z.equipe: soin(a, z.degats, z.de)
			elif a.equipe != z.equipe and a.hauteur < 1.0: blesse(a, z.degats, z.de, z.est_super)
		if z.genre == "spores" and mode == "floraison":
			var e := 1 - z.equipe
			if arbre2(e).distance_to(z.pos) < z.r + 1.5: frappe_arbre(e, z.degats, z.de, z.est_super)
	for i in range(zones.size() - 1, -1, -1):
		if zones[i].age >= zones[i].duree:
			if visuel: fx.zone_fin(zones[i])
			zones.remove_at(i)

func blesse(a: Acteur, d: float, de: Acteur, sup := false) -> void:
	if not a.ciblable(): return
	if mode == "final" and a == boss:
		boss.ia.ebranle(d, de)
		_charge(de, d * 0.6, sup)
		if visuel: fx.nombre(a, d, Color(0.8, 0.8, 0.8))
		return
	var n := a.encaisse(d, de)
	if n <= 0.0: return
	if de:
		de.calme = 0.0
		de.stats.degats += int(n)
		_charge(de, n, sup)
	if visuel:
		fx.nombre(a, n, Color.WHITE if a.equipe == 1 else Color("ff8a8a"))
		if de and de.humain: son("impact", a.p3(), -5.0)
		elif a.humain: son("impact", a.p3(), -3.0, 0.8); fx.secoue(clampf(n / a.pv_max * 1.2, 0.05, 0.35)); Sauve.vibre(18)
	if a.pv <= 0.0: tuer(a, de)

func _charge(de: Acteur, n: float, sup: bool) -> void:
	if de == null or de.sec or de.fixe or sup or de.charge >= 1.0: return
	de.charge = minf(1.0, de.charge + n / (float(de.s.super_cout) * de.degats_f))
	if de.charge >= 1.0 and de.humain:
		son("super_pret")
		evenement.emit("super_pret", {})

func soin(a: Acteur, n: float, de: Acteur) -> void:
	var r := a.soigne(n)
	if r < 1.0: return
	if de:
		de.stats.soins += int(r)
		if de != a: _charge(de, r, false)
	if visuel:
		fx.nombre(a, r, Color("8dff7a"))
		fx.soin(a)
		if a.humain: son("soin", a.p3(), -10.0)

func tuer(a: Acteur, de: Acteur) -> void:
	if not a.vivant: return
	a.vivant = false
	a.pv = 0.0
	a.actes = {}
	a.file.clear()
	a.hauteur = 0.0
	a.stats.morts += 1
	a.vit = Vector2.ZERO
	a.t_retour = 0.0 if a.sec or a.fixe else 4.0
	var n := a.gouttes
	if a.sec: n = int(a.s.gouttes) if mode == "nuit" else 0
	a.gouttes = 0
	if n > 0: lache(a.pos, n, Vector2.ZERO, 1.0, 6.5, a)
	if de and not a.fixe:
		if de.fixe and is_instance_valid(de.dernier): de = de.dernier
		de.stats.ko += 1
	if a.sec: points += int(a.s.points)
	if visuel:
		if not a.fixe: a.corps.mourir()
		else: a.corps.visible = false
		fx.ko(a)
		if a.sec: son(a.id + "_ko", a.p3(), -3.0)
		elif not a.fixe:
			son(a.id + "_voix_ko", a.p3(), -2.0)
			son("ko", a.p3(), -2.0)
		if a.humain or (de and de.humain and not a.sec): lent_visuel = 0.22; Sauve.vibre(45)
	evenement.emit("ko", {"qui": a, "par": de})

func retour(a: Acteur) -> void:
	a.vivant = true
	a.pv = a.pv_max
	a.munitions = 3.0
	a.invuln = 2.0
	a.etourdi = 0.0; a.lent = 0.0; a.bouclier = 0.0
	a.pousse = Vector2.ZERO
	a.pos = a.depart
	a.regard = PI / 2 if a.equipe == 0 else -PI / 2
	if visuel:
		a.corps.revivre()
		a.anim("apparition")
		a.montre(0.0)
		fx.retour(a)
		son("retour", a.p3(), -2.0 if a.humain else -10.0)
	evenement.emit("retour", {"qui": a})

# ------------------------------------------------------------ supers

func lance_super(a: Acteur, dir: Vector2, dist := -1.0) -> bool:
	if not a.vivant or a.charge < 1.0 or a.etourdi > 0.0 or not a.actes.is_empty(): return false
	if dir.length() < 0.01: dir = Vector2(sin(a.regard), cos(a.regard))
	dir = dir.normalized()
	var s := a.s
	if dist < 0.0: dist = s.super_portee
	dist = clampf(dist, 1.0, s.super_portee)
	a.charge = 0.0
	a.revele = 1.5
	a.calme = 0.0
	a.delai = 0.35
	a.file.clear()
	a.regard = atan2(dir.x, dir.y)
	a.stats.supers += 1
	a.anim("super")
	son(a.id + "_super", a.p3(), 0.0 if a.humain else -5.0)
	son(a.id + "_voix_super", a.p3(), -2.0 if a.humain else -8.0)
	if visuel: fx.super_debut(a)
	evenement.emit("super", {"qui": a})
	var d: float = s.super_degats * _force(a)
	match s.super:
		"ruee": a.actes = {"n": "ruee", "t": 0.0, "dir": dir, "reste": dist, "mene": true, "resiste": 0.3, "touches": [], "feu": 0.0, "d": d}
		"boule": a.actes = {"n": "boule", "t": 0.0, "dir": dir, "mene": true, "resiste": 0.45, "touches": {}, "d": d}
		"grondement":
			a.actes = {"n": "grondement", "t": 0.0, "fige": true, "d": d}
		"bond":
			var but := libre(a.pos + dir * dist)
			a.actes = {"n": "bond", "t": 0.0, "de": a.pos, "but": but, "mene": true, "intouchable": true, "d": d}
		"tunnel": a.actes = {"n": "tunnel", "t": 0.0, "intouchable": true, "sous_terre": false, "d": d}
		"bourrasque":
			a.file.append([0.12, func():
				var t := _tir(a, "vent", dir, 15.0, s.super_portee, 1.5, s.super_degats)
				t.est_super = true
				t.perce = true])
		"halo":
			var z := zone("halo", a.pos, s.super_portee, 4.0, 330.0 * a.degats_f, a)
			z.pas = 0.4
		"rejeton":
			var p := libre(a.pos + dir * dist)
			for b in acteurs:
				if b.fixe and b.dernier == a and b.vivant: tuer(b, null)
			var r := ajoute("rejeton", a.equipe, {"niveau": a.niveau, "nom": "Rejeton"}, p)
			r.dernier = a
			r.vie_duree = 14.0
			r.ia = IARejeton.new(r)
	return true

func super_avance(a: Acteur, dt: float) -> void:
	var x := a.actes
	x.t += dt
	match x.n:
		"ruee":
			var d := minf(x.reste, 19.0 * dt)
			var av := a.pos
			a.pos = glisse(a.pos, x.dir * d, a.rayon * 0.9)
			a.vit = x.dir * 9.0
			x.reste -= d
			x.feu -= d
			if x.feu <= 0.0:
				x.feu = 1.25
				var z := zone("feu", a.pos, 0.95, 2.6, 240.0 * _force(a), a)
				z.est_super = true
				z.tic = 0.25
			for b in ennemis(a.equipe):
				if not x.touches.has(b) and b.pos.distance_to(a.pos) < b.rayon + 0.9:
					x.touches.append(b)
					blesse(b, x.d, a, true)
					b.pousse += (b.pos - a.pos).normalized() * 8.0
			_casse_zone(a.pos, 0.6, a)
			if x.reste <= 0.0 or av.distance_to(a.pos) < d * 0.2: a.actes = {}
		"boule":
			var v := 10.5
			if a.veut.length() > 0.2: x.dir = (x.dir as Vector2).slerp(a.veut.normalized(), minf(1.0, dt * 2.6)).normalized() if (x.dir as Vector2).dot(a.veut) > -0.95 else (x.dir as Vector2).rotated(dt * 3)
			var but: Vector2 = a.pos + x.dir * v * dt
			if minf(arene.mur(but), arene.eau(but)) < a.rayon:
				var n := _pente(arene.mur if arene.mur(but) < arene.eau(but) else arene.eau, but)
				if (x.dir as Vector2).dot(n) < 0.0:
					x.dir = (x.dir as Vector2).bounce(n).normalized()
					son("impact_mur", a.p3(), -4.0)
					if visuel: fx.poussiere(a.p3(), 6)
			a.pos = glisse(a.pos, x.dir * v * dt, a.rayon * 0.9)
			a.vit = x.dir * v
			a.regard = atan2(x.dir.x, x.dir.y)
			for b in ennemis(a.equipe):
				if b.pos.distance_to(a.pos) < b.rayon + 0.85 and x.t - float(x.touches.get(b, -9.0)) > 0.55:
					x.touches[b] = x.t
					blesse(b, x.d, a, true)
					b.pousse += (b.pos - a.pos).normalized() * 9.0
			if mode == "floraison":
				var e := 1 - a.equipe
				if a.pos.distance_to(arbre2(e)) < 2.6 and x.t - float(x.touches.get("arbre", -9.0)) > 0.5:
					x.touches["arbre"] = x.t
					frappe_arbre(e, x.d, a, true)
			_casse_zone(a.pos, 0.6, a)
			if x.t > 2.2: a.actes = {}
		"grondement":
			if x.t > 0.3 and not x.has("fait"):
				x["fait"] = true
				a.bouclier = a.pv_max * 0.42
				a.bouclier_t = 5.0
				son("bouclier", a.p3(), -4.0)
				if visuel:
					fx.anneau(a.p3(0.1), a.s.super_portee, Color("c8ff7a"), 0.5)
					fx.secoue(0.45)
				for b in ennemis(a.equipe):
					var q := b.pos - a.pos
					if q.length() - b.rayon < a.s.super_portee and b.ciblable():
						blesse(b, x.d, a, true)
						if b != boss:
							b.etourdi = maxf(b.etourdi, 1.3)
							son("etourdi", b.p3(), -6.0)
						b.pousse += q.normalized() * 6.0
				_casse_zone(a.pos, a.s.super_portee, a)
			if x.t > 0.6: a.actes = {}
		"bond":
			var k := minf(1.0, x.t / 0.75)
			a.pos = (x.de as Vector2).lerp(x.but, k)
			a.hauteur = sin(k * PI) * 4.2
			a.vit = Vector2.ZERO
			if k >= 1.0:
				a.hauteur = 0.0
				a.actes = {}
				son("glouk_plouf", a.p3(), 0.0)
				if visuel:
					fx.anneau(a.p3(0.1), 3.1, Color("7fe3ff"), 0.45)
					fx.plouf(a.p3())
					fx.secoue(0.35)
				for b in ennemis(a.equipe):
					if b.pos.distance_to(a.pos) < 3.1 + b.rayon and b.ciblable():
						b.lent = 2.2
						b.lent_f = 0.55
				_souffle(a.pos, 3.1, x.d, a, 7.0, true)
		"tunnel":
			x.sous_terre = x.t > 0.25
			if x.sous_terre and visuel:
				x["pt"] = x.get("pt", 0.0) - dt
				if x.pt <= 0.0:
					x["pt"] = 0.09
					fx.terre(a.p3())
			a.lent = 0.1
			a.lent_f = 1.45
			a.regard = atan2(a.vit.x, a.vit.y) if a.vit.length() > 0.5 else a.regard
			if x.t > 2.5 or (x.t > 0.5 and x.has("sort")):
				a.actes = {}
				a.revele = 1.0
				a.lent = 0.0
				a.anim("apparition")
				son("motte_sortie", a.p3(), 0.0)
				if visuel:
					fx.anneau(a.p3(0.1), a.s.super_portee, Color("c99a6a"), 0.4)
					fx.terre(a.p3(), 14)
					fx.secoue(0.3)
				for b in ennemis(a.equipe):
					if b.pos.distance_to(a.pos) < a.s.super_portee + b.rayon and b.ciblable() and b != boss: b.etourdi = maxf(b.etourdi, 0.7)
				_souffle(a.pos, a.s.super_portee, x.d, a, 9.0, true)

# ------------------------------------------------------------ sève

func lache(p: Vector2, n: int, v: Vector2, h: float, vh: float, de: Acteur = null) -> void:
	for i in n:
		var g := Goutte.new()
		g.pos = p
		g.h = h
		g.vh = vh * rng.randf_range(0.8, 1.1)
		g.vit = v + (Vector2.from_angle(TAU * (i + rng.randf()) / n) * rng.randf_range(1.2, 3.2) if n > 1 or v == Vector2.ZERO else Vector2.ZERO)
		g.interdit = de
		g.interdit_t = 1.0
		gouttes.append(g)
	if n and visuel: son("goutte_tombe", Vector3(p.x, 0, p.y), -9.0)

func _gouttes(dt: float) -> void:
	for i in range(gouttes.size() - 1, -1, -1):
		var g := gouttes[i]
		g.age += dt
		g.interdit_t -= dt
		if g.arbre >= 0:
			g.t += dt / 0.5
			if g.t >= 1.0:
				gouttes.remove_at(i)
				_arrive(g)
			continue
		if g.vers:
			if not g.vers.vivant:
				g.vers = null
				g.t = 0.0
				continue
			g.t += dt / 0.16
			g.pos = g.pos.lerp(g.vers.pos, minf(1.0, g.t))
			g.h = lerpf(g.h, 1.2, minf(1.0, g.t))
			if g.t >= 1.0:
				gouttes.remove_at(i)
				g.vers.gouttes += 1
				if visuel:
					if g.vers.humain:
						son("goutte_prise", g.vers.p3(), -3.0, 1.0 + 0.05 * g.vers.gouttes)
						Sauve.vibre(10)
					fx.prise(g.vers)
			continue
		if not g.sol or g.vit.length() > 0.05:
			g.vh -= 20.0 * dt
			g.h += g.vh * dt
			if g.h < 0.3:
				g.h = 0.3
				if absf(g.vh) > 2.5: g.vh = -g.vh * 0.42; g.vit *= 0.6
				else: g.vh = 0.0; g.sol = true
			if g.sol: g.vit = g.vit.move_toward(Vector2.ZERO, dt * 12.0)
			g.pos = glisse(g.pos, g.vit * dt, 0.3)
			if arene.eau(g.pos) < 0.2 and g.sol: g.pos = libre(g.pos)
		if phase != "jeu" or g.age < 0.3: continue
		var mieux: Acteur = null
		var dm := 1.25
		for a in acteurs:
			if not a.vivant or a.sec or a.fixe or a.hauteur > 0.8 or a.actes.get("sous_terre", false): continue
			if a == g.interdit and g.interdit_t > 0.0: continue
			var att := 0
			for o in gouttes:
				if o.vers == a: att += 1
			if a.gouttes + att >= Donnees.PORTAGE: continue
			var d := a.pos.distance_to(g.pos)
			if d < dm: dm = d; mieux = a
		if mieux:
			g.vers = mieux
			g.t = 0.0

func _arrive(g: Goutte) -> void:
	if mode == "final":
		verse += 1
		if visuel:
			son("goutte_depot", boss.p3(), 0.0, Son.gamme(int(14.0 * verse / objectif)))
			fx.seve(boss.p3(2.5))
		evenement.emit("verse", {"n": verse})
		if verse >= objectif and phase == "jeu": termine(0)
		return
	if mode == "nuit":
		chene_pv = minf(chene_max, chene_pv + chene_max * 0.012)
		points += 1
		if visuel:
			son("goutte_depot", arene.arbres[0], -2.0, Son.gamme(points % 14))
			fx.seve(arene.arbres[0] + Vector3(0, 2, 0))
		return
	if phase != "jeu": return
	_score(g.arbre, 1)

func _score(e: int, n: int, muet := false) -> void:
	score[e] = maxi(0, score[e] + n)
	if n > 0 and derniere:
		_montre_arbre(e)
		termine(e)
		return
	var st := 0
	for i in range(1, 5):
		if score[e] >= int(round(Donnees.SEUILS[i] * objectif / 55.0)): st = i
	if n > 0 and visuel and not muet:
		var pr := float(score[e]) / objectif
		son("goutte_depot", arene.arbres[e], -1.0 if e == 0 else -10.0, Son.gamme(int(pr * 14.0)))
		fx.seve(arene.arbres[e] + Vector3(0, 1.2 + stades[e], 0))
	if st > stades[e]:
		stades[e] = st
		if visuel and not muet and st < 4:
			son("arbre_stade", arene.arbres[e], 0.0 if e == 0 else -4.0)
			fx.stade(arene.arbres[e], Donnees.ALLIE if e == 0 else Donnees.ADVERSE)
			var b: String = ["", "Il soigne ton équipe", "Ton équipe court plus vite", "Ton équipe frappe plus fort", ""][st]
			if e == 1: b = "Ils prennent des forces"
			annonce.emit(("Ton arbre : " if e == 0 else "Leur arbre : ") + Donnees.STADES[st].to_lower(), b, Donnees.ALLIE if e == 0 else Donnees.ADVERSE)
		evenement.emit("stade", {"equipe": e, "stade": st})
	_montre_arbre(e)
	if score[e] >= objectif and phase == "jeu": termine(e)

func progres(e: int) -> float:
	var st := stades[e]
	if st >= 4: return 1.0
	var k := objectif / 55.0
	var a := roundf(Donnees.SEUILS[st] * k)
	var b := roundf(Donnees.SEUILS[st + 1] * k)
	return clampf((score[e] - a) / maxf(1.0, b - a), 0.0, 1.0)

func _montre_arbre(e: int) -> void:
	if visuel: arene.pousse(e, stades[e], progres(e))

func _arbres(dt: float) -> void:
	for a in acteurs:
		if not a.vivant or a.sec or a.fixe: continue
		var but := Vector2.INF
		var r := 3.2
		if mode == "final":
			but = boss.pos
			r = 3.6
		else: but = arbre2(a.equipe)
		var d := a.pos.distance_to(but)
		if d < r and a.gouttes > 0 and a.hauteur < 0.5 and not a.actes.get("sous_terre", false):
			a.depot_t -= dt
			if a.depot_t <= 0.0:
				a.depot_t = 0.12
				a.gouttes -= 1
				a.stats.depots += 1
				var g := Goutte.new()
				g.pos = a.pos
				g.arbre = a.equipe
				g.de = a.p3(1.6)
				gouttes.append(g)
				if a.humain: Sauve.vibre(8)
				if a.gouttes == 0: a.anim("depot")
		if mode == "floraison" and stades[a.equipe] >= 1 and d < 4.6 and a.pv < a.pv_max and a.calme > 0.8:
			a.pv = minf(a.pv_max, a.pv + a.pv_max * 0.11 * dt)

func frappe_arbre(e: int, d: float, de: Acteur, sup := false) -> void:
	if mode != "floraison" or phase != "jeu": return
	fissure[e] += d
	if visuel:
		arene.souffrir(e)
		if e == 0: evenement.emit("arbre_touche", {})
		son("arbre_coup", arene.arbres[e], -6.0)
	while fissure[e] >= 1200.0:
		fissure[e] -= 1200.0
		if score[e] <= 0: continue
		_score(e, -1)
		if de: de.stats.vols += 1
		var dir := (de.pos - arbre2(e)).normalized() if de else Vector2.RIGHT
		lache(arbre2(e) + dir * 1.9, 1, dir * 3.0, 1.6, 5.0)
	if de: _charge(de, d * 0.35, sup)

func frappe_chene(d: float) -> void:
	if phase != "jeu" or mode != "nuit": return
	chene_pv -= d
	if visuel:
		arene.souffrir(0)
		son("arbre_coup", arene.arbres[0], -3.0)
		evenement.emit("arbre_touche", {})
	if chene_pv <= 0.0:
		chene_pv = 0.0
		termine(1)

func casse(o: Dictionary, de: Acteur) -> void:
	o.t = 25.0
	if de: de.stats.cosses += 1
	lache(o.pos, 2, Vector2.ZERO, 0.6, 5.5)
	if visuel:
		if o.noeud: o.noeud.visible = false
		son("cosse_casse", Vector3(o.pos.x, 0, o.pos.y), -3.0)
		fx.cosse(Vector3(o.pos.x, 0.5, o.pos.y))

func _cosses(dt: float) -> void:
	for o in cosses:
		if o.t > 0.0:
			o.t -= dt
			if o.t <= 0.0 and o.noeud:
				o.noeud.visible = true
				fx.rebond(o.noeud, 0.05, 1.0)

func termine(e: int) -> void:
	if phase == "fin": return
	phase = "fin"
	gagnant = e
	tirs.clear()
	for z in zones:
		if visuel: fx.zone_fin(z)
	zones.clear()
	for a in acteurs:
		a.veut = Vector2.ZERO
		a.file.clear()
		a.actes = {}
		a.hauteur = 0.0
		if visuel and not a.fixe and a.vivant and a != boss: a.anim("victoire" if a.equipe == e else "defaite")
	if visuel:
		if mode == "floraison" and score[e] >= objectif:
			arene.fleurir(e)
			son("arbre_fleur")
		elif e == 0 and mode != "floraison":
			arene.fleurir(0)
			son("arbre_fleur")
		if e == 0 and mode == "final" and boss and boss.corps:
			boss.corps.refleurir()
			boss.anim("victoire")
	fini.emit(resultat())

func resultat() -> Dictionary:
	var l: Array = []
	for a in acteurs:
		if not a.sec and not a.fixe: l.append({"id": a.id, "nom": a.nom, "equipe": a.equipe, "humain": a.humain, "habillage": a.habillage, "stats": a.stats})
	return {"gagnant": gagnant, "score": score.duplicate(), "stades": stades.duplicate(), "mode": mode, "joueurs": l, "vague": vague, "points": points, "duree": ecoule, "verse": verse}

func son(n: String, p = null, vol := 0.0, h := 1.0) -> void:
	if visuel: Son.jouer(n, p, vol, h)
