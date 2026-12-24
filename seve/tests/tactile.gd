extends Node
## Parcours complet au doigt : leçon, menus, partie, pause, retour Android, sauvegarde abîmée.
var ok := 0
var ko := 0
var m: Main
func v(n: String, b: bool) -> void:
	if b: ok += 1
	else: ko += 1
	print("ok   " if b else "RATE ", n)
func att(t := 0.1) -> void: await get_tree().create_timer(t, true, false, true).timeout
func ech(p: Vector2) -> Vector2: return get_viewport().get_screen_transform() * p
func touche(i: int, p: Vector2, bas: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i; e.position = ech(p); e.pressed = bas
	Input.parse_input_event(e)
	if i == 0 and DisplayServer.get_name() == "headless" or i == 0:
		var s := InputEventMouseButton.new()
		s.device = -1; s.button_index = MOUSE_BUTTON_LEFT; s.pressed = bas; s.position = ech(p); s.global_position = s.position
		if not Input.is_emulating_mouse_from_touch(): Input.parse_input_event(s)
func glisse(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i; e.position = ech(p)
	Input.parse_input_event(e)
func tape(p: Vector2) -> void:
	touche(0, p, true)
	await att(0.05)
	touche(0, p, false)
	await att(0.12)
func bouton(t: String) -> Galet:
	for g in get_tree().root.find_children("*", "", true, false):
		if g is Galet and g.texte == t and g.is_visible_in_tree(): return g
	return null
func appuie(t: String) -> bool:
	var g := bouton(t)
	if g == null: return false
	await tape(g.get_global_transform_with_canvas() * (g.size / 2))
	return true
func attends(f: Callable, t := 12.0) -> bool:
	var d := Time.get_ticks_msec()
	while Time.get_ticks_msec() - d < t * 1000:
		if f.call(): return true
		await get_tree().process_frame
	return false

func _lance(r: Dictionary) -> void:
	m.lancer(r)
	await attends(func(): return m.partie != null and m.partie._etape == "presente" and not m._occupe, 20)
	m.partie._passe = true
	await attends(func(): return m.partie._etape == "compte", 5)
	m.partie._go()
	await attends(func(): return m.voile.k <= 0.0)

func _tape_jusqu(e: String) -> bool:
	for i in 40:
		if m.menus.ecran == e and not m.menus._bloque: return true
		await tape(Vector2(800, 360))
		await att(0.6 if m.menus._bloque else 0.1)
	return false

func _ready() -> void:
	# sauvegarde abîmée
	var bak := {}
	for f in ["user://profil.json", "user://profil.json.bak"]:
		if FileAccess.file_exists(f): bak[f] = FileAccess.get_file_as_string(f)
	for t in ["", "{\"graines\":", "[1,2]", "{\"graines\":-5,\"heros\":[\"x\",3],\"choix\":\"zz\",\"habillages\":{\"pic\":[9,\"a\"]},\"petales\":[],\"quetes\":[1],\"reglages\":{\"musique\":\"fort\"}}"]:
		var f := FileAccess.open("user://profil.json", FileAccess.WRITE); f.store_string(t); f.close()
		if FileAccess.file_exists("user://profil.json.bak"): DirAccess.remove_absolute("user://profil.json.bak")
		Sauve.charger()
		v("sauvegarde abîmée tolérée", Sauve.p.choix == "braise" and Sauve.p.graines >= 0 and Sauve.p.quetes.size() == 3 and Sauve.p.reglages.musique is float)
	Sauve.p = Sauve.neuf(); Sauve.p.graines = 77; Sauve.verifier_jour(); Sauve.sauver(); Sauve.p.graines = 88; Sauve.sauver()
	var f := FileAccess.open("user://profil.json", FileAccess.WRITE); f.store_string("{cassé"); f.close()
	Sauve.charger()
	v("reprise sur la copie de secours", Sauve.p.graines == 77)
	Sauve.jetable = true
	Sauve.p = Sauve.neuf()
	Sauve.verifier_jour()
	Engine.time_scale = 2.0
	m = load("res://main.tscn").instantiate()
	add_child(m)
	v("premier lancement : leçon", await attends(func(): return m.partie != null and m.partie.c != null and m.partie._etape == "jeu", 60))
	var h := m.partie.hud
	var c := m.partie.c
	var j := c.joueur
	await attends(func(): return m.voile.k <= 0.0)
	# étape 0 : aller au cercle
	touche(1, Vector2(250, 520), true); glisse(1, Vector2(340, 520))
	v("le pouce gauche fait courir", await attends(func(): return j.vit.length() > 2.0, 3))
	v("leçon : cercle atteint", await attends(func():
		var r := c.chemin(j.pos, c.libre(j.depart + Vector2(5, 0)))
		if r.size() > 1: glisse(1, h.manche_g.o + (r[mini(2, r.size() - 1)] - j.pos).normalized() * 80)
		return m.partie.lecon.e >= 1, 8))
	touche(1, h.manche_g.p, false)
	j.pos = c.libre(j.pos)
	v("leçon : gouttes ramassées", await attends(func():
		for g in c.gouttes:
			if g.sol and not g.vers: j.pos = g.pos
		return m.partie.lecon.e >= 2, 8))
	v("leçon : versé", await attends(func():
		if m.partie.lecon.e == 2: j.pos = c.arbre2(0) + Vector2(2.4, 0.4)
		return m.partie.lecon.e >= 3, 8))
	await att(0.9)
	m.partie.lecon.cible.pos = c.libre(j.pos + Vector2(3.5, 0))
	var mu := j.munitions
	touche(2, h.centre_tir(), true); await att(0.05); touche(2, h.centre_tir(), false); await att(0.1)
	v("appui bref : tir", j.munitions < mu)
	v("leçon : touché", await attends(func():
		if j.munitions >= 1.0 and j.delai <= 0.0: h.auto(false)
		return m.partie.lecon.e >= 4, 10))
	await att(0.9)
	j.munitions = 3.0
	v("leçon : visée", await attends(func():
		if j.delai <= 0.0 and j.munitions >= 1.0 and h.manche_d.i < 0 and m.partie.lecon.e == 4:
			var d: Vector2 = (m.partie.lecon.cible.pos - j.pos).normalized() * 85
			touche(2, h.centre_tir(), true); glisse(2, h.centre_tir() + d); touche(2, h.centre_tir() + d, false)
			h.manche_d.vise = true
		return m.partie.lecon.e >= 5, 10))
	await att(0.9)
	touche(2, h.centre_super(), true); await att(0.05); touche(2, h.centre_super(), false)
	v("super au bouton", await attends(func(): return j.stats.supers > 0, 3))
	v("leçon finie, accueil", await attends(func(): return m.partie == null and m.menus.visible and m.menus.ecran == "accueil" and not m._occupe, 14))
	await attends(func(): return m.voile.k <= 0.0)
	await att(0.5)
	for t in [["Héros", "fiche"], ["Aventure", "aventure"], ["Quêtes", "quetes"], ["Floraison", "modes"], ["Boutique", "boutique"], ["Cosses", "cosses"], ["Habitués", "profil"]]:
		var b := await appuie(t[0])
		await att(0.45)
		v("menu %s" % t[0], b and (m.menus.ecran == t[1] or m.menus.ecran == "heros"))
		m.retour()
		await att(0.45)
		v("retour vers l'accueil", m.menus.ecran == "accueil")
	v("bouton JOUER", await appuie("JOUER"))
	await attends(func(): return m.partie != null and m.partie._etape == "presente", 20)
	m.partie._passe = true
	await attends(func(): return m.partie._etape == "compte", 5)
	touche(1, Vector2(250, 520), true)
	v("partie lancée", await attends(func(): return m.partie != null and m.partie._etape == "jeu", 20))
	h = m.partie.hud; c = m.partie.c; j = c.joueur
	glisse(1, Vector2(250, 430))
	await att(0.2)
	v("pouce posé pendant le décompte", j.veut.length() > 0.5)
	await attends(func(): return m.voile.k <= 0.0)
	touche(2, h.centre_tir(), true); glisse(2, h.centre_tir() + Vector2(70, 0))
	await att(0.3)
	v("deux doigts : court et vise", j.veut.length() > 0.5 and h.manche_d.vise and (c.fx.visee.visible or c.fx.visee2.visible))
	glisse(2, h.centre_tir() + Vector2(4, 0)); mu = j.munitions; touche(2, h.centre_tir(), false)
	await att(0.05)
	v("revenir au centre annule le tir", j.munitions >= mu)
	m.retour()
	await att(0.1)
	v("retour Android : pause", get_tree().paused and h.manche_g.i < 0)
	touche(1, Vector2(250, 430), false)
	await att(0.1)
	v("reprendre", await appuie("Reprendre") and not get_tree().paused)
	await tape(h.rect_pause().get_center())
	v("bouton pause", get_tree().paused)
	v("abandonner", await appuie("Abandonner"))
	m.partie.pauser()
	v("pause refusée pendant le voile", not get_tree().paused)
	v("retour à l'accueil", await attends(func(): return m.partie == null and m.menus.ecran == "accueil" and not m._occupe, 14))
	await attends(func(): return m.voile.k <= 0.0)
	# fin de partie et gains
	await appuie("JOUER")
	await attends(func(): return m.partie != null and m.partie._etape == "jeu", 20)
	var g0: int = Sauve.p.graines
	m.partie.c._score(0, 55)
	await att(0.05)
	v("gains enregistrés dès la fin", Sauve.p.graines > g0)
	v("résultats affichés", await attends(func(): return m.menus.visible and m.menus.ecran == "resultats" and not m._occupe, 16))
	v("gains crédités", Sauve.p.graines > g0 and Sauve.petales(Sauve.p.choix) >= 8)
	await attends(func(): return m.voile.k <= 0.0)
	await att(0.5)
	v("continuer", await appuie("Continuer"))
	await att(0.3)
	v("accueil final", m.menus.ecran == "accueil")
	# la nuit s'arrête avec un résultat
	await _lance({"mode": "nuit", "arene": "chene", "difficulte": 0.5, "equipes": [Menus.regle_rapide("braise", "nuit", "chene").equipes[0]]})
	m.partie.c.vague = 6
	g0 = Sauve.p.graines
	m.retour(); await att(0.1)
	v("nuit : terminer", await appuie("Terminer"))
	v("nuit : résultat et record", await attends(func(): return m.menus.visible and m.menus.ecran == "resultats" and not m._occupe, 14) and Sauve.p.nuit_record == 6 and Sauve.p.graines > g0)
	await attends(func(): return m.voile.k <= 0.0)
	await att(0.4)
	await appuie("Continuer"); await att(0.3)
	# un chapitre gagné : dialogue, aventure, puis accueil sans boucle
	m.menus.va("aventure"); m.menus.chapitre = 0; m.menus.va("chapitre")
	await _lance(m.menus._regle_chapitre())
	m.partie.c._score(0, 60)
	await attends(func(): return m.menus.visible and m.menus.ecran == "resultats" and not m._occupe, 16)
	await attends(func(): return m.voile.k <= 0.0)
	await att(0.4)
	await appuie("Continuer")
	await att(0.2)
	v("chapitre : dialogue de fin", m.menus.ecran == "dialogue")
	v("chapitre : retour à l'aventure", await _tape_jusqu("aventure"))
	await att(0.4)
	m.retour(); await att(0.3)
	v("aventure : retour à l'accueil", m.menus.ecran == "accueil" and Sauve.p.chapitre == 1)
	# écrans larges et carrés : aucun bouton hors champ
	if m.menus.resultat.is_empty(): m.menus.resultat = {"gagnant": 0, "score": [55, 20], "mode": "floraison", "joueurs": [], "vague": 0, "points": 0, "duree": 100.0, "verse": 0}
	for t in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1024, 768)]:
		get_window().size = t
		await att(0.2)
		for e in ["accueil", "modes", "fiche", "quetes", "reglages", "chapitre", "resultats"]:
			m.menus.va(e, false)
			await att(0.42)
			var vue := Rect2(Vector2(-14, -14), get_viewport().get_visible_rect().size + Vector2(28, 28))
			var dehors := ""
			for g in m.menus.find_children("*", "", true, false):
				if g is Galet and g.is_visible_in_tree() and not g._dans_defilement():
					var r: Rect2 = Rect2(g.global_position, g.size)
					if not vue.encloses(r): dehors += g.texte + str(r)
			if dehors != "": v("%s en %s : %s" % [e, t, dehors], false)
			else: ok += 1
	print("TACTILE %d ok, %d ratés" % [ok, ko])
	DirAccess.remove_absolute("user://profil.json")
	if FileAccess.file_exists("user://profil.json.bak"): DirAccess.remove_absolute("user://profil.json.bak")
	for k in bak:
		var w := FileAccess.open(k, FileAccess.WRITE); w.store_string(bak[k]); w.close()
	get_tree().quit()
