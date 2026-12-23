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

func _ready() -> void:
	moi = self
	get_tree().auto_accept_quit = false
	randomize()
	couche = CanvasLayer.new()
	couche.layer = 10
	add_child(couche)
	menus = Menus.new()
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
	await get_tree().process_frame
	if vitrine == null:
		vitrine = Vitrine.new()
		add_child(vitrine)
		vitrine.monter(menus._arene_du_moment())
		menus.vitrine = vitrine
	menus.visible = true
	menus.va(ecran, false)
	Son.musique("menu")
	Son.ambiance(vitrine.arene.id)
	await get_tree().process_frame
	await get_tree().process_frame

func lancer(r: Dictionary) -> void:
	if _occupe: return
	_occupe = true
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
	partie.terminee.connect(_fin)
	partie.quittee.connect(_quitte)
	partie.set_process(false)
	for i in 4: await get_tree().process_frame
	partie.set_process(true)
	_mesure = 0.0
	_lent = 0.0

func _quitte() -> void:
	if _occupe: return
	_occupe = true
	if partie.regle.mode == "entrainement" and not Sauve.p.entraine:
		Sauve.p.entraine = true
		Sauve.sauver()
	if partie.regle.get("rapide", false) and partie.regle.mode == "floraison":
		var id: String = Sauve.p.choix
		if Sauve.petales(id) > 15: Sauve.ajoute_petales(id, -4)
		Sauve.p.serie = 0
		Sauve.p.parties += 1
		Sauve.sauver()
	await voile.ferme("Sève", "")
	await _accueil("aventure" if partie.regle.has("chapitre") else "accueil")
	voile.ouvre()
	_occupe = false

func _fin(r: Dictionary) -> void:
	if _occupe: return
	_occupe = true
	var g := gagne(r, partie.regle)
	menus.resultat = r
	menus.gains = g
	await voile.ferme("", "")
	await _accueil("resultats")
	menus.vitrine.montre(Sauve.p.choix, Sauve.porte(Sauve.p.choix))
	voile.ouvre()
	_occupe = false

## Calcule et enregistre ce que rapporte une partie.
static func gagne(r: Dictionary, regle: Dictionary) -> Dictionary:
	var g := {"petales": 0, "graines": 0}
	var moi_: Dictionary = {}
	for j in r.joueurs:
		if j.humain: moi_ = j
	var v: bool = r.gagnant == 0
	var id: String = Sauve.p.choix
	var s: Dictionary = moi_.stats
	for q in [["depot", s.depots], ["ko", s.ko], ["super", s.supers], ["vol", s.vols], ["cosse", s.cosses]]: Sauve.avance_quete(q[0], q[1])
	if r.mode == "floraison":
		var st := 0
		for i in range(1, 5):
			if r.score[0] >= roundf(Donnees.SEUILS[i] * regle.get("objectif", 55) / 55.0): st = i
		Sauve.avance_quete("soin", st)
		if v: Sauve.avance_quete("victoire")
	if r.mode == "nuit": Sauve.avance_quete("vague", r.vague - (0 if v else 1))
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
	elif r.mode == "floraison":
		Sauve.p.parties += 1
		var p := Sauve.petales(id)
		if v:
			Sauve.p.victoires += 1
			Sauve.p.serie += 1
			g.petales = 8 + mini(4, Sauve.p.serie - 1)
			g.graines = 18 + s.depots + mini(8, s.ko)
		else:
			Sauve.p.serie = 0
			g.petales = 0 if p < 15 else (-3 if p < 80 else -5)
			g.graines = 6 + s.depots / 2
		g["serie"] = Sauve.p.serie
	elif r.mode == "nuit":
		var n: int = r.vague - 1
		if r.vague > Sauve.p.nuit_record:
			Sauve.p.nuit_record = r.vague
			g["record"] = true
		g.petales = mini(12, n)
		g.graines = mini(120, n * 6 + r.points / 6)
	Sauve.ajoute_petales(id, g.petales)
	Sauve.p.graines += g.graines
	Sauve.sauver()
	return g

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
