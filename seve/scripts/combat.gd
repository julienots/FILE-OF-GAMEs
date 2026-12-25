class_name Combat extends Node3D
## Le match : règles, tirs, zones, gouttes, arbres. Tourne aussi sans image pour l'équilibrage.

signal fini(r: Dictionary)
signal annonce(txt: String, sous: String, couleur: Color)
signal evenement(nom: String, info: Dictionary)

class Tir extends RefCounted:
	var genre: String; var pos: Vector2; var dir: Vector2; var v: float; var reste: float; var portee: float; var r: float
	var degats: float; var equipe: int; var de: Acteur; var touches: Array = []; var h := 0.9; var age := 0.0; var bonus := 0.0
	var depuis: Vector2; var but: Vector2; var duree := 0.0; var perce := false; var tour := 0.0; var est_super := false; var decal := Vector2.ZERO; var mort := false; var arbre := false
	var rebonds := 0; var guide := 0.0; var retour := false; var effet := {}

class Zone extends RefCounted:
	var genre: String; var pos: Vector2; var r: float; var duree: float; var age := 0.0; var degats: float; var tic := 0.0; var pas := 0.5; var equipe: int; var de: Acteur; var vue: Node3D; var est_super := false; var num := 0; var plus := {}

class Goutte extends RefCounted:
	var pos: Vector2; var h := 0.4; var vit: Vector2; var vh := 0.0; var age := 0.0; var vers: Acteur; var arbre := -1; var t := 0.0; var de: Vector3; var sol := false; var interdit: Acteur; var interdit_t := 0.0; var valeur := 1; var genre := "seve"; var camp := -1

const LOBES := ["cloche", "nuage"] ## tirs qui passent au-dessus des murs
const SUPERS_LOBES := ["bond", "rejeton", "tunnel", "averse", "racines", "foudre", "meteore", "eclipse", "ruche", "aimant", "maelstrom", "renaissance", "nuee", "bal"]
var barrages: Array = [] ## les murs de rondins debout
var regles: Regles ## modes de la 2.0, vide pour Floraison, Nuit blanche et l'Aventure
var fruits: Array = [] ## {genre, pos, t, noeud, garde}
var t_fruit := 14.0
var place := 0 ## rang du joueur dans la Brume
var faune: Faune
var regle: Dictionary
var camp := 0 ## camp du joueur de ce téléphone : c'est lui qu'on montre en bleu, à gauche
var dos := false ## le terrain se regarde depuis l'autre bord
var hasard := RandomNumberGenerator.new() ## celui des bots : il ne doit pas toucher au hasard de la partie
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
var lien: Lien ## partie en ligne
var recule := 0.0 ## retard de l'image sur le dernier pas (en ligne)
var _num := 0
var muet := false ## on rejoue des pas déjà vécus
var _nz := 0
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
	for e in r.equipes.size():
		for f: Dictionary in r.equipes[e]:
			if f.get("humain", false): camp = e
	camp = r.get("camp", camp)
	dos = camp == 1 and mode != "brume"
	difficulte = r.get("difficulte", 0.4)
	duree = r.get("duree", 180.0)
	temps = duree
	objectif = r.get("objectif", Donnees.SEUILS[4])
	vagues_max = r.get("vagues", 0)
	if r.has("graine"): rng.seed = r.graine
	else: rng.randomize()
	hasard.seed = rng.seed ^ 0x5e7e
	arene = Arene.creer(r.arene)
	add_child(arene)
	regles = Regles.creer(mode)
	if regles:
		regles.c = self
		arene.sans_source()
		if mode == "brume": arene.sans_arbres()
	if visuel:
		fx = FX.new()
		add_child(fx)
		fx.prepare(self)
	_grille()
	for p: Vector3 in arene.cosses: ajoute_cosse(p)
	_passages()
	var solos: Array = arene.solos.duplicate() if mode == "brume" else []
	if solos.size(): solos = solos.slice(rng.randi() % solos.size()) + solos
	for e in r.equipes.size():
		var l: Array = r.equipes[e]
		for i in l.size():
			var q: Vector3 = solos[e] if e < solos.size() else arene.departs[e % 2][i % arene.departs[e % 2].size()]
			var a := ajoute(l[i].id, e, l[i], Vector2(q.x, q.z))
			if a.humain: joueur = a
			if not a.humain: a.ia = IA.new(a, i, l[i].get("adresse", difficulte))
	var av: Array = r.get("avance", [0, 0])
	for e in 2:
		if av[e] > 0: _score(e, av[e], true)
	if regles:
		if visuel and mode != "brume":
			for e in 2: arene.pousse(e, 1, 0.6)
		regles.prepare()
	elif mode != "floraison":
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
	else:
		faune = Faune.creer(r.arene, arene)
		if faune:
			add_child(faune)
			faune.envol.connect(func(e: String, p: Vector3): Son.jouer("oiseau_envol" if e == "oiseau" else e, p, -9.0) if e in ["oiseau", "lapin", "grenouille"] else null)

func ajoute_cosse(p: Vector3) -> void:
	var d := {"pos": Vector2(p.x, p.z), "t": 0.0, "noeud": null}
	if visuel:
		d.noeud = Arene.modele("cosse")
		add_child(d.noeud)
		d.noeud.position = p
		d.noeud.rotation.y = randf() * TAU
	cosses.append(d)

# ------------------------------------------------------------ objets de carte

var _ressorts: Array = [] ## noeuds, dans l'ordre d'arene.ressorts

func _passages() -> void:
	if not visuel or mode in ["final", "nuit"]: return
	for x: Dictionary in arene.ressorts:
		var o := Objet.creer("ressort")
		add_child(o)
		o.position = Vector3(x.de.x, 0, x.de.y)
		var d: Vector2 = x.vers - x.de
		o.rotation.y = atan2(d.x, d.y)
		_ressorts.append(o)
	for l: Array in arene.terriers:
		for p: Vector2 in l:
			var o := Objet.creer("terrier")
			add_child(o)
			o.position = Vector3(p.x, 0, p.y)

func _emprunte(a: Acteur) -> void:
	if a.passage > 0.0 or a.sec or a.fixe or a.hauteur > 0.3 or not a.actes.is_empty() or a.etourdi > 0.0: return
	for i in arene.ressorts.size():
		var x: Dictionary = arene.ressorts[i]
		if a.pos.distance_to(x.de) > 0.72: continue
		a.passage = 1.6
		a.actes = {"n": "saut", "t": 0.0, "mene": true, "de": a.pos, "vers": x.vers, "d": clampf(a.pos.distance_to(x.vers) / 9.0, 0.5, 0.8)}
		son("ressort", a.p3(), 0.0 if a.humain else -6.0)
		if visuel:
			_ressorts[i].jouer("rebond")
			fx.anneau(a.p3(0.1), 1.3, Color("ffd7a0"), 0.3)
			if a.humain: Sauve.vibre(25)
		return
	for l: Array in arene.terriers:
		for k in 2:
			if a.pos.distance_to(l[k]) > 0.72: continue
			if regles is ModeNoix and regles.porteur == a: return
			a.passage = 3.5
			a.actes = {"n": "terrier", "t": 0.0, "mene": true, "intouchable": true, "sous_terre": true, "vers": l[1 - k]}
			son("terrier_entre", a.p3(), 0.0 if a.humain else -6.0)
			if visuel: fx.terre(a.p3(), 14)
			return

func pose_fruit(g: String, p: Vector2, garde := false) -> void:
	p = libre(p)
	var n: Node3D
	if visuel:
		n = montre_fruit(g, p)
		son("fruit_apparait", n.position, -8.0)
	fruits.append({"genre": g, "pos": p, "t": 0.0, "noeud": n, "garde": garde})

func montre_fruit(g: String, p: Vector2) -> Node3D:
	var n := Objet.creer(g)
	add_child(n)
	n.position = Vector3(p.x, 0, p.y)
	fx.rebond(n, 0.05, 1.0)
	return n

func mange_fruit(f: Dictionary, a: Acteur) -> void:
	fruits.erase(f)
	if f.noeud: f.noeud.queue_free()
	if a == null: return
	a.stats.fruits += 1
	if a.humain: Sauve.vibre(16)
	son("fruit_pris", a.p3(), 0.0 if a.humain else -9.0)
	if visuel: fx.prise(a)
	if mode == "brume" and f.genre == "fruit_force":
		a.puissance += 1
		a.pv_max += a.s.pv * 0.08
		a.pv = minf(a.pv_max, a.pv + a.s.pv * 0.08)
		a.degats_f *= 1.07
		return
	match f.genre:
		"fruit_vitesse": a.vif = 6.0
		"fruit_force": a.fort = 7.0
		"fruit_bouclier":
			a.bouclier = maxf(a.bouclier, a.pv_max * 0.3)
			a.bouclier_t = 9.0

const FRUITS := ["fruit_vitesse", "fruit_force", "fruit_bouclier"]

func _fruits(dt: float) -> void:
	if mode in ["entrainement", "final"]: return
	for f in fruits.duplicate():
		f.t += dt
		if f.t < 0.35: continue
		for a in acteurs:
			if a.vivant and not a.sec and not a.fixe and a.hauteur < 0.8 and not a.actes.get("sous_terre", false) and a.pos.distance_to(f.pos) < 0.95:
				mange_fruit(f, a)
				break
	t_fruit -= dt
	if t_fruit > 0.0: return
	t_fruit = rng.randf_range(20.0, 27.0)
	if mode == "brume" or fruits.size() >= 4: return
	# deux fruits identiques, en miroir : personne n'est avantagé
	for essai in 30:
		var p := Vector2(rng.randf_range(2.5, arene.taille.x * 0.32), rng.randf_range(-0.42, 0.42) * arene.taille.y)
		if minf(arene.mur(p), arene.eau(p)) < 0.9 or minf(arene.mur(Vector2(-p.x, p.y)), arene.eau(Vector2(-p.x, p.y))) < 0.9: continue
		var g: String = FRUITS[rng.randi() % 3]
		pose_fruit(g, p)
		if mode != "nuit": pose_fruit(g, Vector2(-p.x, p.y))
		return

func ajoute(id: String, e: int, fiche: Dictionary, p: Vector2) -> Acteur:
	var a := Acteur.new()
	add_child(a)
	a.num = _num
	_num += 1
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
	# on ne marche pas sur un ressort par distraction
	var pas_la: Array = []
	for x: Dictionary in arene.ressorts: pas_la.append(x.de)
	for l: Array in arene.terriers: pas_la.append_array(l)
	for p: Vector2 in pas_la:
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var i := Vector2i(((p - astar.offset) / PAS).round()) + Vector2i(dx, dy)
				if astar.is_in_boundsv(i) and astar.get_point_position(i).distance_to(p) < 0.95: astar.set_point_weight_scale(i, 6.0)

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

## Passe au-dessus de tout, sans sortir de la carte. À la fin du vol, penser à libre().
func survole(p: Vector2, d: Vector2, r: float) -> Vector2:
	var b := arene.taille * 0.5 - Vector2(r, r)
	return (p + d).clamp(-b, b)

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

func ami(e: int) -> bool: return e == camp
## Camp tel que ce téléphone le montre : 0 pour le sien.
func cote(e: int) -> int:
	if e < 0: return e
	if mode == "brume": return 0 if e == camp else (e + 1 if e < camp else e)
	return 0 if e == camp else 1
## L'inverse de cote, à deux camps.
func reel(k: int) -> int: return camp if k == 0 else 1 - camp
func teinte(e: int) -> Color: return Donnees.ALLIE if e == camp else Donnees.ADVERSE

func visible_pour(a: Acteur, e: int) -> bool:
	return a.equipe == e or not a.cache

# ------------------------------------------------------------ boucle

func _process(dt: float) -> void:
	if arene == null or not visuel: return
	dt = minf(dt, 0.1)
	if lien: lien.avance(dt)
	else:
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
	if regles: regles.montre(dt)
	if faune: faune.bouge(dt, pieds)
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
	barrages.clear()
	for z in zones:
		if z.genre == "barrage" and z.age < z.duree: barrages.append(z)
	_caches()
	# l'ordre s'inverse à chaque pas : aucune équipe ne joue toujours la première
	var ordre := acteurs.duplicate()
	_inverse = not _inverse
	if _inverse: ordre.reverse()
	for a: Acteur in ordre:
		if lien and lien.tient(a): lien.joue(a, dt)
		elif a.vivant and a.ia and a.etourdi <= 0.0: a.ia.pense(dt)
		if phase != "jeu": return
		if is_instance_valid(a):
			a.avancer(dt)
			if a.vivant and not (mode in ["final", "nuit"]): _emprunte(a)
	_separe()
	_tirs(dt)
	_zones(dt)
	_gouttes(dt)
	_cosses(dt)
	_fruits(dt)
	if regles == null and phase == "jeu": _arbres(dt)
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
		if a.revele > 0.0 or a.gouttes >= 5 or not (arene.herbe(a.pos) or a.furtif > 0.0): continue
		if regles is ModeNoix and regles.porteur == a: continue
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
	elif regles:
		regles.avance(dt)
		return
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
	for i in range(l.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var x = l[i]
		l[i] = l[j]
		l[j] = x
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

## Un habitué prend la place de quelqu'un qui n'est plus là.
func nouvelle_ia(a: Acteur) -> IA:
	var i := 0
	for b in acteurs:
		if b == a: break
		if b.equipe == a.equipe and not b.sec and not b.fixe: i += 1
	return IA.new(a, i, clampf(regle.get("releve", 0.55), 0.0, 1.0))

## Le pouce du joueur de ce téléphone.
func pousse(v: Vector2) -> void:
	if lien: lien.veut = v
	elif joueur: joueur.veut = v

# ------------------------------------------------------------ attaques

## Le coup part ici pour tout le monde. En ligne, l'hôte arrondit la visée, la note et l'envoie avec le pas.
func attaque(a: Acteur, dir: Vector2, dist := -1.0) -> bool:
	if lien == null: return _attaque(a, dir, dist)
	return lien.coup(a, Lien.TIR, dir, dist if dist > 0.0 else (9.0 if regles and not regles.peut_tirer(a) else float(a.s.portee)))

func lance_super(a: Acteur, dir: Vector2, dist := -1.0) -> bool:
	if lien == null: return _lance_super(a, dir, dist)
	return lien.coup(a, Lien.SUPER, dir, dist if dist > 0.0 else float(a.s.super_portee))

## Coupe court à un super qu'on peut finir avant l'heure (le tunnel).
func sort_du_super(a: Acteur) -> bool:
	if lien: return lien.coup(a, Lien.SORT, Vector2.RIGHT, 1.0)
	return _sort(a)

func _sort(a: Acteur) -> bool:
	if a.actes.is_empty() or a.actes.has("sort"): return false
	a.actes["sort"] = true
	return true

func _attaque(a: Acteur, dir: Vector2, dist := -1.0) -> bool:
	if regles and a.vivant and a.etourdi <= 0.0 and a.actes.is_empty() and phase == "jeu" and regles.geste(a, dir, dist if dist > 0.0 else 9.0): return true
	if regles and not regles.peut_tirer(a): return false
	if not a.vivant or a.munitions < 1.0 or a.delai > 0.0 or a.etourdi > 0.0 or not a.actes.is_empty(): return false
	if dir.length() < 0.01: dir = Vector2(sin(a.regard), cos(a.regard))
	dir = dir.normalized()
	var s := a.s
	a.munitions -= 1.0
	a.regard = atan2(dir.x, dir.y)
	a.delai = 0.3 + (float(s.get("cadence", 0.0)) * (int(s.n) - 1))
	a.revele = 1.2
	a.calme = 0.0
	if not (lien and lien.deja_joue(a)):
		a.anim(Bestiaire.geste(a))
		son(Bestiaire.bruit_tir(a), a.p3(), -2.0 if a.humain else -7.0)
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
		"ricochet", "jet":
			for i in int(s.n):
				a.file.append([s.delai + i * float(s.cadence), func():
					var t := _tir(a, "noisette" if s.genre == "ricochet" else "eau", dir.rotated(rng.randf_range(-1, 1) * float(s.ouverture)), s.v, s.portee, s.r, s.degats)
					if s.genre == "ricochet": t.rebonds = s.rebonds
					else: t.effet = {"pousse": 1.6}
					if i % 2 == 0: _eclair(a, dir)])
		"dagues", "traits", "lunes":
			a.file.append([s.delai, func():
				for i in int(s.n):
					var k := (float(i) / (int(s.n) - 1) - 0.5) * float(s.ouverture)
					var t := _tir(a, {"dagues": "dague", "traits": "trait", "lunes": "lune"}[s.genre], dir.rotated(k), s.v, s.portee, s.r, s.degats)
					match s.genre:
						"dagues": t.effet = {"dos": s.dos}
						"traits": t.guide = s.guide
						"lunes": t.perce = true
				_eclair(a, dir)])
		"aiguille":
			a.file.append([s.delai, func():
				var t := _tir(a, "aiguille", dir, s.v, s.portee, s.r, s.degats)
				t.effet = {"lent": s.ralentit, "duree": 1.3}
				_eclair(a, dir)])
		"arc": a.file.append([s.delai, func(): _arc(a, dir)])
		"souffle":
			if visuel: fx.souffle(a, dir, s.portee, s.ouverture, s.delai, float(s.cadence) * int(s.n))
			for i in int(s.n):
				a.file.append([s.delai + i * float(s.cadence), func(): _cone(a, dir, s.portee, s.ouverture, s.degats, 0.8, s.brulure)])
		_: Bestiaire.tir(self, a, dir, dist)
	if faune: faune.bruit(a.p3(), 1.0)
	return true

## Éclair : instantané, saute sur deux voisins.
func _arc(a: Acteur, dir: Vector2) -> void:
	var s := a.s
	var points := PackedVector3Array([a.corps.bouche() if visuel and a.corps is Corps else a.p3(1.0)])
	var b: Acteur
	var dm := 1e9
	for x in ennemis(a.equipe):
		var q := x.pos - a.pos
		var l := q.length()
		if l - x.rayon > float(s.portee) or not x.ciblable() or x.hauteur > 1.2: continue
		if l > 0.8 and absf(dir.angle_to(q)) > float(s.ouverture) + x.rayon / l: continue
		if not visible_pour(x, a.equipe) and l > 2.5: continue
		if not vue(a.pos, x.pos, 0.02) or barrages.size() and Bestiaire.barre(self, a.pos, x.pos, a.equipe): continue
		var n := l + absf(dir.angle_to(q)) * 4.0
		if n < dm: dm = n; b = x
	if b == null:
		var fin := a.pos + dir * float(s.portee)
		var k := 0.3
		while k < float(s.portee):
			var p := a.pos + dir * k
			if mode == "floraison" and p.distance_to(arbre2(1 - a.equipe)) < 2.0:
				frappe_arbre(1 - a.equipe, float(s.degats) * _force(a), a)
				fin = p
				break
			var pris := false
			for o in cosses:
				if o.t <= 0.0 and p.distance_to(o.pos) < 0.95:
					casse(o, a)
					pris = true
					break
			if pris or arene.mur(p) < 0.03:
				fin = p
				break
			k += 0.25
		points.append(Vector3(fin.x, 0.7, fin.y))
	else:
		var touches: Array = []
		var d := float(s.degats) * _force(a)
		while b and touches.size() < 3:
			touches.append(b)
			points.append(b.p3(0.8))
			var ici := b.pos
			blesse(b, d, a)
			d *= 0.55
			b = null
			dm = 3.8
			for x in ennemis(a.equipe):
				if touches.has(x) or not x.ciblable() or x.pos.distance_to(ici) > dm or not vue(ici, x.pos): continue
				dm = x.pos.distance_to(ici)
				b = x
	if visuel: fx.foudre(points)
	_eclair(a, dir)

func _tir(a: Acteur, g: String, dir: Vector2, v: float, portee: float, r: float, d: float) -> Tir:
	var t := Tir.new()
	t.genre = g; t.dir = dir; t.v = v; t.reste = portee; t.portee = portee; t.r = r; t.degats = d * _force(a); t.equipe = a.equipe; t.de = a
	t.pos = a.pos + dir * 0.45
	if arene.mur(t.pos) < 0.05: t.pos = a.pos
	t.tour = rng.randf() * TAU
	if a.humain: t.decal = a.decal
	tirs.append(t)
	return t

func _force(a: Acteur) -> float:
	return a.degats_f * (1.12 if mode == "floraison" and stades[a.equipe] >= 3 else 1.0) * (1.2 if a.fort > 0.0 else 1.0)

func _eclair(a: Acteur, dir: Vector2) -> void:
	if visuel: fx.eclair(a, dir)

func enflamme(b: Acteur, d: float, de: Acteur, duree := 2.0) -> void:
	if not b.ciblable(): return
	if b.brule.is_empty(): son("brulure", b.p3(), -5.0)
	b.brule = {"t": duree, "tic": minf(0.5, b.brule.get("tic", 0.5)), "d": d, "de": de}

func _cone(a: Acteur, dir: Vector2, portee: float, demi: float, d: float, recul: float, feu := 0.0) -> void:
	var n := 0
	for b in ennemis(a.equipe):
		var q := b.pos - a.pos
		var l := q.length()
		if l - b.rayon > portee or not b.ciblable(): continue
		if l > 0.7 and absf(dir.angle_to(q)) > demi + b.rayon / l * 0.6: continue
		if not vue(a.pos, b.pos, 0.02) or barrages.size() and Bestiaire.barre(self, a.pos, b.pos, a.equipe): continue
		blesse(b, d * _force(a), a)
		if feu > 0.0: enflamme(b, feu * a.degats_f * 0.25, a)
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

func _tirs(pas: float) -> void:
	var nuits: Array[Zone] = []
	for z in zones:
		if z.genre == "eclipse": nuits.append(z)
	for t in tirs:
		var dt := pas
		for z in nuits:
			if z.equipe != t.equipe and t.pos.distance_to(z.pos) < z.r: dt = pas * 0.35
		t.age += dt
		if t.guide > 0.0: _guide(t, dt)
		if t.retour:
			var q := t.de.pos - t.pos
			if not t.de.vivant or q.length() < 0.8 or t.age > 4.0:
				t.mort = true
				continue
			t.dir = q.normalized()
		if Bestiaire.vole(self, t, dt): continue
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
			var stop := _touche(t)
			if t.genre == "lune" and not t.retour and (stop or t.reste <= 0.0):
				t.retour = true
				t.touches.clear()
				t.reste = 99.0
				break
			if (stop or t.reste <= 0.0) and Bestiaire.bout(self, t): break
			if stop or t.reste <= 0.0:
				t.mort = true
				if t.reste <= 0.0 and visuel: fx.fin_tir(t)
				break
	var j := 0
	for i in tirs.size():
		if not tirs[i].mort:
			tirs[j] = tirs[i]
			j += 1
	tirs.resize(j)

## Le trait courbe sa route vers l'adversaire le plus proche de son axe.
func _guide(t: Tir, dt: float) -> void:
	var b: Acteur
	var m := 0.95
	for x in ennemis(t.equipe):
		if not x.ciblable() or not visible_pour(x, t.equipe): continue
		var q := x.pos - t.pos
		if q.length() > 6.5: continue
		var an := absf(t.dir.angle_to(q))
		if an < m: m = an; b = x
	if b:
		var an := t.dir.angle_to(b.pos - t.pos)
		t.dir = t.dir.rotated(clampf(an, -t.guide * dt, t.guide * dt))

func _touche(t: Tir) -> bool:
	for a in acteurs:
		if not a.vivant or t.touches.has(a): continue
		if a.equipe == t.equipe:
			if t.genre == "lueur" and a != t.de and a.pos.distance_to(t.pos) < a.rayon + t.r + 0.25 and not a.fixe:
				t.touches.append(a)
				soin(a, Donnees.HEROS.luce.soin * t.de.degats_f, t.de)
			elif t.genre == "note": Bestiaire.ami(self, t, a)
			continue
		if not a.ciblable() or a.hauteur > 1.2: continue
		if a.pos.distance_to(t.pos) > a.rayon + t.r: continue
		if Bestiaire.renvoie(self, t, a): return false
		t.touches.append(a)
		if t.genre == "vent":
			blesse(a, t.degats, t.de, true)
			a.pousse = t.dir * (9.0 if a.rayon > 0.8 else 17.0)
			if regles: regles.secoue(a)
			var n := (a.gouttes + 1) / 2
			if n > 0:
				a.gouttes -= n
				lache(a.pos, n, t.dir * 4.0, 0.8, 5.0, a)
			continue
		if t.genre == "vague":
			blesse(a, t.degats, t.de, true)
			a.pousse = t.dir * (8.0 if a.rayon > 0.8 else 19.0)
			if regles: regles.secoue(a)
			continue
		if t.genre == "cocon":
			if visuel: fx.impact(t, a)
			blesse(a, t.degats, t.de, true)
			if a.vivant and a != boss:
				a.etourdi = maxf(a.etourdi, 1.35)
				a.file.clear()
				if a.actes.get("n", "") == "oeuf": return true
				if regles: regles.secoue(a)
				a.hauteur = 0.0
				a.actes = {"n": "tire", "t": 0.0, "mene": true, "vers": t.de.pos + t.dir * 1.5, "cocon": true}
				son("tisse_attrape", a.p3())
			return true
		var d := t.degats
		if t.effet.has("dos") and t.dir.dot(Vector2(sin(a.regard), cos(a.regard))) > 0.35: d *= 1.0 + float(t.effet.dos)
		if t.effet.has("lent"):
			a.lent = maxf(a.lent, t.effet.duree)
			a.lent_f = t.effet.lent
		if t.effet.has("pousse"): a.pousse += t.dir * float(t.effet.pousse) * (0.3 if a.rayon > 0.8 else 1.0)
		if t.bonus > 0.0: d *= 1.0 + t.bonus * (1.0 - t.reste / t.portee)
		if visuel: fx.impact(t, a)
		blesse(a, d, t.de, t.est_super)
		if t.genre in ["rivet", "remige"]: Bestiaire.touche(self, t, a)
		if t.perce: continue
		if t.genre == "rivet": t.mort = true
		return true
	for z in barrages:
		if z.equipe != t.equipe and not t.retour and t.duree <= 0.0 and Bestiaire._au_centre(z, t.pos).distance_to(t.pos) < 0.4 + t.r * 0.5:
			z.plus.pv -= t.degats
			if z.plus.pv <= 0.0: z.age = z.duree
			if visuel:
				fx.impact(t, null)
				son("impact_mur", Vector3(t.pos.x, 0, t.pos.y), -9.0)
			return true
	if regles and not t.retour and regles.arrete(t):
		if visuel: fx.impact(t, null)
		return true
	if t.genre == "vague":
		for z in zones:
			if z.genre == "feu" and z.equipe != t.equipe and z.pos.distance_to(t.pos) < z.r + t.r: z.age = z.duree
		for a in acteurs:
			if a.equipe == t.equipe and a.pos.distance_to(t.pos) < t.r + 0.5: a.brule = {}
		for g in gouttes:
			if g.sol and g.pos.distance_to(t.pos) < t.r + 0.4: g.vit = t.dir * 8.0
	if t.genre == "vent":
		for g in gouttes:
			if g.sol and g.pos.distance_to(t.pos) < t.r + 0.4: g.vit = t.dir * 7.0
	if mode == "floraison":
		var e := 1 - t.equipe
		if not t.arbre and t.pos.distance_to(arbre2(e)) < 1.75 + t.r:
			t.arbre = true
			frappe_arbre(e, t.degats, t.de, t.est_super)
			if visuel: fx.impact(t, null)
			return not (t.genre in ["vent", "vague"])
	for o in cosses:
		if o.t <= 0.0 and t.pos.distance_to(o.pos) < 0.6 + t.r:
			casse(o, t.de)
			return not (t.genre in ["vent", "vague"])
	if t.retour: return false
	if arene.mur(t.pos) < 0.03:
		if t.rebonds > 0:
			var m := _pente(arene.mur, t.pos)
			if t.dir.dot(m) < 0.0: t.dir = t.dir.bounce(m).normalized()
			t.pos += m * (0.06 - arene.mur(t.pos))
			t.rebonds -= 1
			t.degats *= 1.12
			t.reste = maxf(t.reste, 3.4)
			son("impact_mur", Vector3(t.pos.x, 0, t.pos.y), -12.0)
			if visuel: fx.impact(t, null)
			return false
		if visuel:
			fx.impact(t, null)
			son("impact_mur", Vector3(t.pos.x, 0, t.pos.y), -10.0)
		return true
	return false

func _eclate(t: Tir) -> void:
	if Bestiaire.eclate(self, t):
		if visuel: fx.plus.pose(t)
		return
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
	_souffle(t.but, t.r, t.degats, t.de, 4.0, t.est_super)
	if faune: faune.bruit(Vector3(t.but.x, 0, t.but.y), 2.0)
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
	_nz += 1
	z.num = _nz
	z.genre = g; z.pos = p; z.r = r; z.duree = dur; z.degats = d; z.equipe = de.equipe; z.de = de
	zones.append(z)
	if visuel: fx.zone(z)
	return z

func _zones(dt: float) -> void:
	for z in zones:
		z.age += dt
		z.tic -= dt
		Bestiaire.zone_pas(self, z, dt)
		if z.tic > 0.0: continue
		z.tic = z.pas
		Bestiaire.zone_bat(self, z)
		for a in acteurs:
			if not a.vivant or a.pos.distance_to(z.pos) > z.r + a.rayon * 0.6: continue
			if Bestiaire.zone_tic(self, z, a): continue
			if z.genre == "halo":
				if a.equipe == z.equipe: soin(a, z.degats, z.de)
			elif z.genre == "eclipse":
				if a.equipe == z.equipe: a.munitions = minf(3.0, a.munitions + 0.22)
				else:
					a.lent = maxf(a.lent, 0.6)
					a.lent_f = 0.55
					blesse(a, z.degats, z.de, true)
			elif a.equipe != z.equipe and a.hauteur < 1.0: blesse(a, z.degats, z.de, z.est_super)
		if z.genre == "spores" and mode == "floraison":
			var e := 1 - z.equipe
			if arbre2(e).distance_to(z.pos) < z.r + 1.5: frappe_arbre(e, z.degats, z.de, z.est_super)
	for i in range(zones.size() - 1, -1, -1):
		if zones[i].age >= zones[i].duree:
			var z := zones[i]
			if visuel: fx.zone_fin(z)
			zones.remove_at(i)
			Bestiaire.zone_fin(self, z)
			if phase == "fin": return

func blesse(a: Acteur, d: float, de: Acteur, sup := false) -> void:
	if not a.ciblable(): return
	var vole := false
	if de and de.coup_double and a.equipe != de.equipe:
		de.coup_double = false
		de.furtif = 0.0
		d *= 2.0
		vole = true
	if mode == "final" and a == boss:
		boss.ia.ebranle(d, de)
		_charge(de, d * 0.6, sup)
		if visuel: fx.nombre(a, d, Color(0.8, 0.8, 0.8))
		return
	var n := a.encaisse(d, de)
	if n <= 0.0: return
	if vole and a.gouttes > 0 and not de.sec:
		var k := mini(3, a.gouttes)
		a.gouttes -= k
		de.gouttes = mini(Donnees.PORTAGE, de.gouttes + k)
	if de:
		de.calme = 0.0
		de.stats.degats += int(n)
		_charge(de, n, sup)
		if de.plus.has("lune") and de.vivant and a.equipe != de.equipe: soin(de, n * 0.34, null)
	if visuel:
		fx.nombre(a, n, Color("ff8a8a") if ami(a.equipe) else Color.WHITE)
		if de and de.humain: son("impact", a.p3(), -5.0)
		elif a.humain: son("impact", a.p3(), -3.0, 0.8); fx.secoue(clampf(n / a.pv_max * 1.2, 0.05, 0.35)); Sauve.vibre(18)
	if a.pv <= 0.0: tuer(a, de)

func _charge(de: Acteur, n: float, sup: bool) -> void:
	if de == null or de.sec or de.fixe or sup or de.charge >= 1.0 or de.plus.has("lune"): return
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
	if Bestiaire.sursaut(self, a, de): return
	a.vivant = false
	a.plus = {}
	a.pv = 0.0
	a.actes = {}
	a.file.clear()
	a.hauteur = 0.0
	a.stats.morts += 1
	a.brule = {}
	a.enracine = 0.0; a.furtif = 0.0; a.vif = 0.0; a.fort = 0.0
	a.coup_double = false
	a.serie_ko = 0
	a.vit = Vector2.ZERO
	a.t_retour = 0.0 if a.sec or a.fixe else 4.0
	var n := a.gouttes
	if a.sec: n = int(a.s.gouttes) if mode == "nuit" else 0
	a.gouttes = 0
	if n > 0: lache(a.pos, n, Vector2.ZERO, 1.0, 6.5, a)
	if de and not a.fixe:
		if de.fixe and is_instance_valid(de.dernier): de = de.dernier
		de.stats.ko += 1
		de.serie_ko += 1
	if regles: regles.sur_ko(a, de)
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
	for b in acteurs:
		if b.ia is IA: b.ia.apprend_ko(a, de)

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

func _lance_super(a: Acteur, dir: Vector2, dist := -1.0) -> bool:
	if not a.vivant or a.charge < 1.0 or a.etourdi > 0.0 or not a.actes.is_empty(): return false
	if regles: regles.secoue(a)
	if dir.length() < 0.01: dir = Vector2(sin(a.regard), cos(a.regard))
	dir = dir.normalized()
	var s := a.s
	if s.super == "copie":
		var m := Bestiaire.modele(self, a)
		s = Donnees.HEROS[m]
		a.plus["copie"] = m
		if visuel: fx.plus.copie(a, m)
		son("nuance_copie", a.p3(), -2.0 if a.humain else -8.0)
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
	if faune: faune.bruit(a.p3(), 2.0)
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
		"averse":
			var p := a.pos + dir * dist
			for i in 8:
				var q := p + Vector2.from_angle(i * 2.4 + rng.randf() * 0.5) * (0.4 + 2.3 * sqrt(i / 7.0))
				a.file.append([0.28 + i * 0.11, func():
					var t := _tir(a, "marron", dir, 10.0, 6.0, 1.35, s.super_degats)
					t.depuis = q - dir * 0.8
					t.but = q
					t.duree = 0.55
					t.est_super = true
					if visuel: fx.menace(q, 1.35, 0.55, a.equipe)])
		"deferlante":
			a.file.append([0.14, func():
				var t := _tir(a, "vague", dir, 11.0, s.super_portee, 1.6, s.super_degats)
				t.est_super = true
				t.perce = true
				son("nacre_vague", a.p3(), -2.0)])
		"ombre":
			a.furtif = 4.2
			a.revele = 0.0
			a.coup_double = true
			if visuel: fx.fumee(a.p3(0.4), Color("3a3f58"))
		"cocon":
			a.file.append([0.1, func():
				var t := _tir(a, "cocon", dir, 17.0, s.super_portee, 0.45, s.super_degats)
				t.est_super = true])
		"racines":
			var touches: Array = []
			for i in 8:
				a.file.append([0.12 + i * 0.065, func():
					var p := a.actes.get("o", a.pos) as Vector2 + dir * (1.1 + i * 1.12)
					_jaillit(a, p, d, touches, i)])
			a.actes = {"n": "racines", "t": 0.0, "fige": true, "o": a.pos}
		"foudre":
			a.actes = {"n": "foudre", "t": 0.0, "mene": true, "intouchable": true, "but": libre(a.pos + dir * dist), "d": d}
		"meteore":
			a.actes = {"n": "meteore", "t": 0.0, "de": a.pos, "but": libre(a.pos + dir * dist), "mene": true, "intouchable": true, "d": d}
		"eclipse":
			a.file.append([0.18, func():
				var z := zone("eclipse", a.pos + dir * maxf(0.0, dist - 1.0), 3.9, 5.0, s.super_degats * a.degats_f, a)
				z.pas = 0.4
				son("selene_eclipse", Vector3(z.pos.x, 0, z.pos.y))])
		_: Bestiaire.lance(self, a, s, dir, dist, d)
	return true

func _jaillit(a: Acteur, p: Vector2, d: float, touches: Array, i: int) -> void:
	if absf(p.x) > arene.taille.x / 2 or absf(p.y) > arene.taille.y / 2: return
	if visuel:
		fx.racine(p, 0.95)
		if i % 3 == 0: son("sylve_racines", Vector3(p.x, 0, p.y), -3.0)
	for b in ennemis(a.equipe):
		if touches.has(b) or not b.ciblable() or b.pos.distance_to(p) > 1.05 + b.rayon: continue
		touches.append(b)
		blesse(b, d, a, true)
		if b.vivant and b != boss: b.enracine = maxf(b.enracine, 1.7)
	if mode == "floraison" and not touches.has("arbre") and arbre2(1 - a.equipe).distance_to(p) < 2.2:
		touches.append("arbre")
		frappe_arbre(1 - a.equipe, d, a, true)
	_casse_zone(p, 0.9, a)

func super_avance(a: Acteur, dt: float) -> void:
	var x := a.actes
	var sp: float = Bestiaire.fiche(a).get("super_portee", 3.0)
	x.t += dt
	match x.n:
		"saut":
			var k := minf(1.0, x.t / float(x.d))
			a.pos = (x.de as Vector2).lerp(x.vers, k)
			a.hauteur = sin(k * PI) * 3.2
			a.vit = (x.vers - x.de).normalized() * 5.0
			if k >= 1.0:
				a.hauteur = 0.0
				a.actes = {}
				if visuel: fx.poussiere(a.p3(), 6)
		"terrier":
			if x.t > 0.55:
				a.pos = x.vers
				a.actes = {}
				a.revele = 0.4
				a.anim("apparition")
				son("terrier_sort", a.p3(), 0.0 if a.humain else -6.0)
				if visuel: fx.terre(a.p3(), 14)
		"tire":
			a.pos = glisse(a.pos, ((x.vers as Vector2) - a.pos) * minf(1.0, dt * 9.0), a.rayon * 0.9, true)
			a.vit = Vector2.ZERO
			if x.t > 0.45:
				a.actes = {}
				if arene.eau(a.pos) < a.rayon * 0.7: a.pos = libre(a.pos)
		"racines":
			if x.t > 0.7: a.actes = {}
		"foudre":
			a.vit = Vector2.ZERO
			if x.t > 0.16 and not x.get("parti", false):
				x["parti"] = true
				x["sous_terre"] = true
				if visuel: fx.foudre(PackedVector3Array([a.p3(0.5), a.p3(9.0)]), 1.6)
			if x.t > 0.42:
				a.pos = x.but
				a.actes = {}
				a.revele = 1.0
				son("orage_frappe", a.p3())
				a.anim("tir")
				if visuel:
					fx.foudre(PackedVector3Array([a.p3(10.0), a.p3(0.2)]), 2.4)
					fx.anneau(a.p3(0.1), 2.7, Color("9fb4ff"), 0.4)
					fx.secoue(0.4)
				for b in ennemis(a.equipe):
					if b.pos.distance_to(a.pos) < 2.7 + b.rayon and b.ciblable() and b != boss: b.etourdi = maxf(b.etourdi, 0.6)
				_souffle(a.pos, 2.7, x.d, a, 5.0, true)
		"meteore":
			var k := clampf((x.t - 0.2) / 0.85, 0.0, 1.0)
			a.vit = Vector2.ZERO
			if x.t > 0.2 and not x.get("vole", false):
				x["vole"] = true
				a.anim("super_boucle")
				son("brasero_envol", a.p3())
				if visuel: fx.menace(x.but, 3.0, 0.85, a.equipe)
			a.pos = (x.de as Vector2).lerp(x.but, k * k * (3.0 - 2.0 * k))
			a.hauteur = 7.0 * (1.0 - pow(2.0 * k - 1.0, 4.0)) * (1.0 if k < 0.5 else 1.0 - pow(k * 2.0 - 1.0, 2.0) * 0.4)
			if k >= 1.0:
				a.hauteur = 0.0
				a.actes = {}
				a.anim("super_fin")
				son("brasero_impact", a.p3())
				if visuel:
					fx.anneau(a.p3(0.1), 3.0, Color("ff8a3a"), 0.45)
					fx.terre(a.p3(), 14)
					fx.secoue(0.6)
				for b in ennemis(a.equipe):
					if b.pos.distance_to(a.pos) < 3.0 + b.rayon: enflamme(b, 80.0 * a.degats_f, a)
				_souffle(a.pos, 3.0, x.d, a, 8.0, true)
				var z := zone("feu", a.pos, 2.1, 3.0, 230.0 * _force(a), a)
				z.est_super = true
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
					fx.anneau(a.p3(0.1), sp, Color("c8ff7a"), 0.5)
					fx.secoue(0.45)
				for b in ennemis(a.equipe):
					var q := b.pos - a.pos
					if q.length() - b.rayon < sp and b.ciblable():
						blesse(b, x.d, a, true)
						if b != boss:
							b.etourdi = maxf(b.etourdi, 1.3)
							son("etourdi", b.p3(), -6.0)
						b.pousse += q.normalized() * 6.0
				_casse_zone(a.pos, sp, a)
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
					fx.anneau(a.p3(0.1), sp, Color("c99a6a"), 0.4)
					fx.terre(a.p3(), 14)
					fx.secoue(0.3)
				for b in ennemis(a.equipe):
					if b.pos.distance_to(a.pos) < sp + b.rayon and b.ciblable() and b != boss: b.etourdi = maxf(b.etourdi, 0.7)
				_souffle(a.pos, sp, x.d, a, 9.0, true)
		_: Bestiaire.avance(self, a, x, dt)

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
				if g.genre == "couronne":
					regles.ramasse(g.vers, g)
					if visuel: fx.prise(g.vers)
					if phase != "jeu": return
					continue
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
			if g.genre == "seve" and a.gouttes + att >= Donnees.PORTAGE: continue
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
		son("goutte_depot", arene.arbres[e], -1.0 if ami(e) else -10.0, Son.gamme(int(pr * 14.0)))
		fx.seve(arene.arbres[e] + Vector3(0, 1.2 + stades[e], 0))
	if st > stades[e]:
		stades[e] = st
		if visuel and not muet and st < 4:
			son("arbre_stade", arene.arbres[e], 0.0 if ami(e) else -4.0)
			fx.stade(arene.arbres[e], teinte(e))
			var b: String = ["", "Il soigne ton équipe", "Ton équipe court plus vite", "Ton équipe frappe plus fort", ""][st]
			if not ami(e): b = "Ils prennent des forces"
			annonce.emit(("Ton arbre : " if ami(e) else "Leur arbre : ") + Donnees.STADES[st].to_lower(), b, teinte(e))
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
				g.de = Vector3(a.pos.x, 1.6, a.pos.y)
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
		if ami(e): evenement.emit("arbre_touche", {})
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
	if regles == null: lache(o.pos, 2, Vector2.ZERO, 0.6, 5.5)
	elif mode == "brume":
		o.t = 1e9
		pose_fruit("fruit_force", o.pos, true)
	else: pose_fruit(FRUITS[rng.randi() % 3], o.pos)
	if faune: faune.bruit(Vector3(o.pos.x, 0, o.pos.y), 1.5)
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
		elif regles:
			if e < 2 and mode != "brume": arene.fleurir(e)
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
		if not a.sec and not a.fixe: l.append({"id": a.id, "nom": a.nom, "equipe": cote(a.equipe), "humain": a.humain, "vrai": a.vrai, "habillage": a.habillage, "stats": a.stats, "habitue": a.habitue, "place": regles.places.get(a, 0) if regles is ModeBrume else 0})
	return {"gagnant": cote(gagnant), "score": [score[reel(0)], score[reel(1)]] if mode != "brume" else score.duplicate(), "stades": [stades[reel(0)], stades[reel(1)]] if mode != "brume" else stades.duplicate(), "mode": mode, "joueurs": l, "vague": vague, "points": points, "duree": ecoule, "verse": verse, "place": _place_finale(), "arene": arene.id}

## Le rang du joueur en Brume, même si la fin a été sifflée avant qu'on l'ait vue venir.
func _place_finale() -> int:
	if not regles is ModeBrume or place > 0 or joueur == null: return place
	place = regles.places.get(joueur, 1 if gagnant == joueur.equipe else clampi(regles.restants, 2, 6))
	return place

func son(n: String, p = null, vol := 0.0, h := 1.0) -> void:
	if visuel and not muet: Son.jouer(n, p, vol, h)
