extends Node
## Défauts trouvés à la relecture de la 2.0 : chacun a son contrôle, pour qu'ils ne reviennent pas.
var ok := 0
var rate := 0
func v(t: String, b: bool, d = "") -> void:
	if b: ok += 1
	else: rate += 1
	print("ok   " if b else "RATÉ ", t, "" if b else "  " + str(d))
func f(id: String) -> Dictionary: return {"id": id, "nom": id, "adresse": 0.7, "humain": false}
func combat(mode: String, eq: Array, g := 1, ar := "clairiere") -> Combat:
	var c := Combat.new()
	add_child(c)
	c.prepare({"mode": mode, "arene": ar, "equipes": eq, "visuel": false, "difficulte": 0.6, "graine": g, "duree": Donnees.MODES[mode].duree})
	return c
func passe(c: Combat, s: float) -> void:
	for i in int(s * 30): c.avancer(1.0 / 30)
func seuls(c: Combat, l: Array) -> void:
	for a in c.acteurs:
		if not l.has(a): a.ia = null; a.vivant = false; a.t_retour = 1e9
func stats() -> Dictionary: return {"degats": 0, "soins": 0, "ko": 0, "morts": 0, "depots": 0, "vols": 0, "supers": 0, "cosses": 0, "buts": 0, "couronnes": 0, "fruits": 0, "tenu": 0.0, "bulles": 0}

func _ready() -> void: _go.call_deferred()
func _go() -> void:
	Sauve.jetable = true
	Sauve.p = Sauve.neuf()
	var trois := [f("pic"), f("braise"), f("mousse")]
	# brume : tout le monde a une place, sans doublon
	var c := combat("brume", [trois, trois])
	c.acteurs[2].humain = true
	c.acteurs[2].vrai = true
	c.tuer(c.acteurs[4], null)
	c.tuer(c.acteurs[2], null)
	var pl: Array = c.resultat().joueurs.map(func(j): return j.place)
	pl.sort()
	v("brume : places de 1 à 6", pl == [1, 2, 3, 4, 5, 6] and c.phase == "fin", pl)
	c.free()
	# noix : le KO du porteur près de son arbre ne marque pas contre lui, un vrai tir marque
	var contre := 0
	for k in 12:
		c = combat("noix", [[f("pic")], [f("braise")]], k)
		var n: ModeNoix = c.regles
		var a := c.acteurs[0]
		seuls(c, [])
		a.vivant = true
		a.pos = c.arbre2(0) + Vector2([2.2, 2.6, 3.0][k % 3], 0)
		a.regard = randf() * TAU
		n.porteur = a; n.lanceur = a; n.touche = 0
		passe(c, 0.15)
		c.tuer(a, c.acteurs[1])
		passe(c, 1.0)
		contre += c.score[1]
		c.free()
	v("noix : pas de but contre soi en tombant dans son cercle", contre == 0, contre)
	c = combat("noix", [[f("pic")], [f("braise")]])
	var n: ModeNoix = c.regles
	seuls(c, [])
	var a := c.acteurs[0]
	a.vivant = true
	a.pos = c.libre(c.arbre2(1) - Vector2(5.5, 0))
	n.porteur = a
	n.geste(a, c.arbre2(1) - a.pos, 9.0)
	passe(c, 1.5)
	v("noix : lancée dans l'arbre d'en face, elle marque", c.score[0] == 1, c.score)
	c.free()
	c = combat("noix", [trois, trois])
	n = c.regles
	seuls(c, [c.acteurs[1]])
	c.acteurs[1].pos = c.libre(Vector2(-9.688, 3.312))
	n.pos = c.acteurs[1].pos
	while c.phase == "jeu" and c.score[0] == 0 and c.ecoule < 60.0: c.avancer(1.0 / 30)
	v("noix : un bot seul va marquer sans tourner autour du terrier", c.score[0] == 1 and c.ecoule < 30.0, c.ecoule)
	c.free()
	var mur := 0
	for ar: String in Donnees.ARENES:
		if not FileAccess.file_exists("res://data/arenes/%s.json" % ar): continue
		c = combat("noix", [[f("pic")], [f("braise")]], 1, ar)
		n = c.regles
		seuls(c, [])
		for r: Dictionary in c.arene.ressorts:
			for i in 9:
				a = c.acteurs[0]
				a.pos = (r.de as Vector2).lerp(r.vers, i / 8.0)
				n.porteur = a; n.pos = a.pos
				n.lache()
				if c.arene.mur(n.pos) < n.R * 0.4: mur += 1
		c.free()
	v("noix : jamais lâchée dans un mur", mur == 0, mur)
	c = combat("escargot", [trois, trois])
	passe(c, 45)
	var t := 0.0
	for x in c.acteurs: t += x.stats.tenu
	v("escargot : le temps passé avec lui est compté", t > 5.0, t)
	c.free()
	# prolongations bornées, couronne ramassée trop tard
	for m in ["cercle", "couronnes"]:
		c = combat(m, [[f("pic")], [f("braise")]])
		seuls(c, [])
		passe(c, Donnees.MODES[m].duree + 50.0)
		v("%s : sans rien faire, la partie finit" % m, c.phase == "fin" and c.gagnant >= 0, c.temps)
		if m == "couronnes":
			var g := Combat.Goutte.new()
			g.camp = 1
			var av: int = c.score[0]
			c.regles.ramasse(c.acteurs[0], g)
			v("couronnes : rien ne compte après la fin", c.score[0] == av)
		c.free()
	# cocon pendant un saut, racines mortelles
	c = combat("floraison", [[f("tisse")], [f("pic")]])
	seuls(c, [])
	c.arene.ressorts.clear()
	c.arene.terriers.clear()
	a = c.acteurs[0]
	var b := c.acteurs[1]
	b.vivant = true; a.vivant = true
	b.pos = c.libre(Vector2(6, 5)); a.pos = b.pos - Vector2(2, 0)
	b.actes = {"n": "saut", "t": 0.01, "mene": true, "de": b.pos, "vers": b.pos + Vector2(5, 0), "d": 0.6}
	c._tir(a, "cocon", Vector2.RIGHT, 17.0, 8.8, 0.45, 10.0).pos = b.pos
	passe(c, 1.5)
	v("cocon en plein saut : on retombe", b.hauteur == 0.0 and b.actes.is_empty(), b.hauteur)
	b.invuln = 0.0; b.pv = 5.0; b.enracine = 0.0
	c._jaillit(a, b.pos, 900.0, [], 0)
	v("racines mortelles : pas de retour cloué", not b.vivant and b.enracine == 0.0, [b.vivant, b.enracine])
	c.free()
	# gains
	var j := {"id": "pic", "nom": "x", "equipe": 0, "humain": true, "habillage": 0, "stats": stats(), "habitue": "", "place": 0}
	var r := {"gagnant": 1, "score": [0, 0], "stades": [0, 0], "mode": "nuit", "joueurs": [j], "vague": 1, "points": 0, "duree": 9.0, "place": 0}
	for i in 8: load("res://scripts/main.gd").gagne(r, {"mode": "nuit", "rapide": true})
	v("nuit quittée aussitôt : rien", Sauve.p.points == 0 and Sauve.p.cosses[0] == Sauve.neuf().cosses[0] and Sauve.p.vers_cosse == 0, [Sauve.p.points, Sauve.p.vers_cosse])
	Sauve.p.serie = 4
	r.mode = "brume"; r.place = 2; r.duree = 90.0
	load("res://scripts/main.gd").gagne(r, {"mode": "brume", "rapide": true})
	v("brume : deuxième garde sa série", Sauve.p.serie == 4, Sauve.p.serie)
	# boutique
	Sauve.p = Sauve.neuf()
	Sauve.p.graines = 9000; Sauve.p.ambre = 9000
	var of := str(Sauve.offres())
	Sauve.donne(Sauve.offres()[0][0], Sauve.offres()[0][1])
	var av: int = Sauve.p.graines
	v("boutique : on ne repaie pas ce qu'on a", Sauve.offre_prise(0) and Sauve.prend_offre(0).is_empty() and Sauve.p.graines == av)
	Sauve.prend_offre(1)
	v("boutique : les offres ne bougent pas après un achat", str(Sauve.offres()) == of)
	Sauve.p.offres = JSON.parse_string(JSON.stringify(Sauve.p.offres))
	Sauve._assainir()
	v("boutique : identique après relecture du fichier", str(Sauve.offres()) == of, Sauve.p.offres)
	Sauve.p.offres = [["heros", "personne", "ambre", 3.0], 4, {}, []]
	Sauve._assainir()
	v("boutique : fichier abîmé, offres refaites", Sauve.offres().size() == 4)
	# jour, saison, réglages
	Sauve.p.quetes = [{"id": "ko", "n": 1, "fait": 1, "pris": false, "gain": 30}]
	Sauve.p.jour = "2020-01-01"
	av = Sauve.p.graines
	Sauve.verifier_jour()
	v("quête finie hier : payée", Sauve.p.graines == av + 30 and Sauve.p.quetes.size() == 3)
	Sauve.p.points = 900; Sauve.p.or = true; Sauve.p.saison = Saison.numero() + 1
	Sauve.verifier_saison()
	v("horloge en arrière : le passe reste", Sauve.p.points == 900 and Sauve.p.or and Sauve.p.saison == Saison.numero())
	Sauve.p.reglages.qualite = 9
	Sauve._assainir()
	v("qualité bornée", Sauve.p.reglages.qualite == 2)
	var pire := 0
	for x: String in Habitues.TOUS:
		for d in range(0, 420): pire = mini(pire, Habitues.petales(x, clampi(d + 1, 0, 400)) - Habitues.petales(x, clampi(d, 0, 400)))
	v("habitués : pas de chute d'un jour à l'autre", pire > -40, pire)
	print("RELECTURE ", ok, " ok, ", rate, " raté")
	get_tree().quit()
