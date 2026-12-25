class_name Main extends Node
## Chef d'orchestre : chargement, menus, parties, gains.

static var moi: Main
var menus: Menus
var couche: CanvasLayer
var voile: Control
var vitrine: Vitrine
var partie: Partie
var _lent := 0.0
var _mesure := 0.0
var _occupe := false
var _gains := {}

func _ready() -> void:
	moi = self
	get_tree().auto_accept_quit = false
	randomize()
	couche = CanvasLayer.new()
	couche.layer = 10
	add_child(couche)
	menus = EnLigne.new()
	couche.add_child(menus)
	var cv := CanvasLayer.new()
	cv.layer = 50
	add_child(cv)
	voile = Voile.new()
	cv.add_child(voile)
	menus.lance.connect(lancer)
	Son.volumes(Sauve.p.reglages.musique, Sauve.p.reglages.effets)
	qualite()
	voile.plein("Sève", "")
	await get_tree().create_timer(0.3).timeout
	if Sauve.p.entraine: await _accueil()
	else: await _demarre(Menus.regle_lecon())
	voile.ouvre()

static func qualite() -> void:
	var q: int = Sauve.p.reglages.qualite
	var v := moi.get_viewport()
	v.scaling_3d_scale = [0.62, 0.82, 1.0][q]
	v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 2048][q], true)
	Engine.max_fps = 60
	if moi.partie and moi.partie.c: moi.partie.c.arene.qualite(mini(q, 1))
	if moi.vitrine and moi.vitrine.arene: moi.vitrine.arene.qualite(mini(q, 1))

func _accueil(ecran := "accueil") -> void:
	if partie:
		partie.queue_free()
		partie = null
	get_tree().paused = false
	Son.etouffer(false)
	await get_tree().process_frame
	if vitrine == null:
		vitrine = Vitrine.new()
		add_child(vitrine)
		vitrine.monter(menus._arene_du_moment())
		menus.vitrine = vitrine
	menus.visible = true
	menus.va(ecran, false)
	Son.liste(["menu", "menu_b", "menu_c"])
	Son.ambiance(vitrine.arene.id)
	await get_tree().process_frame
	await get_tree().process_frame

func lancer(r: Dictionary) -> void:
	while _occupe and r.get("en_ligne", false): await get_tree().process_frame
	if _occupe: return
	_occupe = true
	if not r.get("en_ligne", false): Salon.quitter()
	var a: Dictionary = Donnees.ARENES[r.arene]
	await voile.ferme(a.nom, Donnees.ASTUCES.pick_random())
	await _demarre(r)
	voile.ouvre()
	_occupe = false

func _demarre(r: Dictionary) -> void:
	get_tree().paused = false
	menus.visible = false
	menus._bloque = false
	if vitrine:
		vitrine.queue_free()
		vitrine = null
		menus.vitrine = null
	if partie:
		partie.queue_free()
		partie = null
	await get_tree().process_frame
	await get_tree().process_frame
	partie = Partie.new()
	add_child(partie)
	partie.demarrer(r)
	partie.c.arene.qualite(mini(Sauve.p.reglages.qualite, 1))
	_gains = {}
	# les gains sont enregistrés dès le coup de sifflet, pas après la fête
	partie.c.fini.connect(func(x: Dictionary): _gains = gagne(x, r))
	partie.terminee.connect(_fin)
	partie.quittee.connect(_quitte)
	partie.set_process(false)
	for i in 4: await get_tree().process_frame
	partie.set_process(true)
	_mesure = 0.0
	_lent = 0.0

func _quitte() -> void:
	if _occupe or not _gains.is_empty(): return # trop tard, la partie est déjà comptée
	if partie.ligne: Salon.quitter()
	partie.fermer()
	if partie.regle.mode == "nuit" and not partie.regle.has("chapitre") and partie.c.vague > 0:
		# la nuit n'a pas de fin : s'arrêter vaut un résultat
		var x := partie.c.resultat()
		_gains = gagne(x, partie.regle)
		await _fin(x)
		return
	_occupe = true
	quetes(partie.c.resultat(), partie.regle)
	Sauve.sauver()
	if partie.regle.has("essai"): menus.choisi = partie.regle.essai
	elif partie.regle.mode == "entrainement" and not Sauve.p.entraine:
		Sauve.p.entraine = true
		Sauve.sauver()
	if partie.regle.get("rapide", false) and partie.regle.mode != "nuit":
		var id: String = Sauve.p.choix
		if Sauve.petales(id) > 15: Sauve.ajoute_petales(id, -4)
		Sauve.p.serie = 0
		Sauve.p.parties += 1
		Sauve.compte("parties")
		Sauve.sauver()
	await voile.ferme("Sève", "")
	await _accueil("aventure" if partie.regle.has("chapitre") else "fiche" if partie.regle.has("essai") else "accueil")
	voile.ouvre()
	_occupe = false

func _fin(r: Dictionary) -> void:
	if _occupe: return
	_occupe = true
	menus.resultat = r
	r["en_ligne"] = partie.ligne
	if partie.ligne and is_instance_valid(Salon.actif): Salon.actif.partie_finie()
	menus.gains = _gains
	await voile.ferme("", "")
	await _accueil("resultats")
	menus.vitrine.montre(Sauve.p.choix, Sauve.porte(Sauve.p.choix))
	voile.ouvre()
	_occupe = false

## Avance les quêtes du jour et renvoie les chiffres du joueur.
static func quetes(r: Dictionary, regle: Dictionary) -> Dictionary:
	var s := {}
	for j in r.joueurs:
		if j.humain: s = j.stats
	var v: bool = r.gagnant == 0
	if regle.mode == "entrainement": return s
	for q in [["depot", s.depots], ["ko", s.ko], ["super", s.supers], ["vol", s.vols], ["cosse", s.cosses], ["fruit", s.fruits], ["but", s.buts], ["couronne", s.couronnes], ["emote", s.bulles]]:
		Sauve.avance_quete(q[0], q[1])
		Sauve.compte(q[0], q[1])
	if r.mode == "floraison":
		Sauve.avance_quete("soin", r.stades[0])
		if v: Sauve.avance_quete("victoire")
	if v: Sauve.avance_quete("gagne")
	if regle.get("rapide", false) and not Sauve.p.modes_jour.has(r.mode) and r.duree > 40.0:
		Sauve.p.modes_jour.append(r.mode)
		Sauve.avance_quete("modes")
	if r.mode == "nuit": Sauve.avance_quete("vague", maxi(0, r.vague - (0 if v else 1)))
	return s

## Calcule et enregistre ce que rapporte une partie.
static func gagne(r: Dictionary, regle: Dictionary) -> Dictionary:
	var g := {"petales": 0, "graines": 0}
	var v: bool = r.gagnant == 0
	var id: String = Sauve.p.choix
	var s := quetes(r, regle)
	if regle.has("chapitre"):
		var n: int = regle.chapitre
		g["chapitre"] = n
		g["offres"] = []
		if v:
			if n >= Sauve.p.chapitre:
				Sauve.p.chapitre = n + 1
				g.graines = 40 + 15 * n
				g.petales = 6
				if Donnees.RALLIEMENTS.has(n) and not Sauve.possede(Donnees.RALLIEMENTS[n]):
					Sauve.debloque(Donnees.RALLIEMENTS[n])
					g.offres.append([0, "heros", Donnees.RALLIEMENTS[n]])
				if n == Donnees.CHAPITRES.size() - 1 and not Sauve.habille("mousse", 2): g.offres.append([0, "habillage", "mousse:2"])
			else: g.graines = 12
		else: g.graines = 6
	elif r.mode != "nuit":
		Sauve.p.parties += 1
		var p := Sauve.petales(id)
		Sauve.compte("parties")
		if v:
			Sauve.p.victoires += 1
			Sauve.p.serie += 1
			Sauve.compte("victoires")
			Sauve.compte("v_" + r.mode)
			g.petales = 8 + mini(4, Sauve.p.serie - 1)
			g.graines = 18 + mini(12, s.depots + s.buts * 4 + s.couronnes + int(s.tenu / 6.0)) + mini(8, s.ko)
		else:
			if r.mode != "brume" or r.place > 3: Sauve.p.serie = 0
			g.petales = 0 if p < 15 else (-3 if p < 80 else -5)
			g.graines = 6 + mini(8, s.depots / 2 + s.buts * 3 + s.couronnes / 2 + int(s.tenu / 12.0))
			if r.mode == "brume":
				# finir deuxième ou troisième n'est pas perdre
				g.petales = [0, 8, 5, 3, 0, -2, -4][clampi(r.place, 1, 6)]
				if p + g.petales < 0: g.petales = 0
				g.graines += maxi(0, 4 - r.place) * 4
		g["serie"] = Sauve.p.serie
	elif r.mode == "nuit":
		var n: int = r.vague - 1
		if r.vague > Sauve.p.nuit_record:
			Sauve.p.nuit_record = r.vague
			g["record"] = true
		g.petales = mini(12, n)
		g.graines = mini(120, n * 6 + r.points / 6)
	if regle.get("rapide", false): _suites(r, g, v)
	Sauve.ajoute_petales(id, g.petales)
	Sauve.p.graines += g.graines
	Sauve.sauver()
	return g

## Saison, cosse en route, première victoire du jour, souvenirs des habitués.
static func _suites(r: Dictionary, g: Dictionary, v: bool) -> void:
	if r.mode == "nuit" and (r.vague < 3 or r.duree < 45.0): return # partir tout de suite ne rapporte rien
	var bien: bool = v or (r.mode == "brume" and r.place <= 2) or (r.mode == "nuit" and r.vague >= 6)
	g["points"] = 40 if bien else 20
	if r.mode == "nuit": g.points = clampi(r.vague * 6, 6, 60)
	if v and Sauve.p.victoire_jour != Saison.jour():
		Sauve.p.victoire_jour = Saison.jour()
		g["premiere"] = true
		g.points += 40
	Sauve.p.points += g.points
	Sauve.p.vers_cosse += 2 if bien else 1
	if Sauve.p.vers_cosse >= Saison.VERS_COSSE:
		Sauve.p.vers_cosse -= Saison.VERS_COSSE
		Sauve.p.cosses[0] += 1
		g["cosse"] = true
	for j: Dictionary in r.joueurs:
		if j.get("habitue", "") != "": Sauve.note_habitue(j.habitue, j.equipe == 0, v if r.mode != "brume" else r.place < j.place)

func _process(dt: float) -> void:
	# qualité automatique : si l'image traîne, on allège
	if partie == null or not Sauve.p.reglages.auto_qualite or get_tree().paused or not OS.has_feature("mobile"): return
	if partie._etape != "jeu": return
	_mesure += dt
	_lent += 1.0
	if _mesure > 4.0:
		var ips := _lent / _mesure
		_mesure = 0.0
		_lent = 0.0
		if ips < 42.0 and Sauve.p.reglages.qualite > 0:
			Sauve.p.reglages.qualite -= 1
			qualite()

func _notification(n: int) -> void:
	if n == NOTIFICATION_WM_GO_BACK_REQUEST: retour()
	elif n == NOTIFICATION_WM_CLOSE_REQUEST:
		Sauve.sauver()
		get_tree().quit()

func retour() -> void:
	if _occupe: return
	if partie: partie.retour_android()
	elif not menus.retour():
		Sauve.sauver()
		get_tree().quit()
