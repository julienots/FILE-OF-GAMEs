extends "res://tests/tactile.gd"
## Chaque mode, de l'accueil aux résultats, au doigt. parcours mode1,mode2,...
func _ready() -> void:
	Sauve.jetable = true
	Sauve.p = Sauve.neuf()
	Sauve.p.entraine = true
	Sauve.p.parties = 5
	Sauve.verifier_jour()
	Engine.time_scale = 2.0
	m = load("res://main.tscn").instantiate()
	add_child(m)
	await attends(func(): return m.menus.ecran == "accueil" and m.voile.k <= 0.0, 40)
	var modes := OS.get_cmdline_user_args()[0].split(",")
	for i in modes.size():
		var mo := modes[i]
		var nom: String = Donnees.MODES[mo].nom
		var avant: Dictionary = Sauve.p.duplicate(true)
		if Sauve.p.mode != mo:
			await appuie(Donnees.MODES[Sauve.p.mode].nom)
			await att(0.5)
			# les cartes de mode n'ont pas de texte de bouton : on vise leur place
			var n := Donnees.ORDRE_MODES.find(mo)
			var cartes := []
			for g in m.menus.get_children():
				if g is Galet and g.texte == "" and g.size.y > 200: cartes.append(g)
			v("%s : sept cartes" % nom, cartes.size() == 7)
			await tape(cartes[n].get_global_transform_with_canvas() * (cartes[n].size / 2))
			await att(0.5)
		v("%s : choisi" % nom, Sauve.p.mode == mo and m.menus.ecran == "accueil")
		await appuie("JOUER")
		v("%s : salon" % nom, await attends(func(): return m.menus.ecran == "salon", 3))
		m.retour()
		v("%s : partie en place" % nom, await attends(func(): return m.partie != null and m.partie._etape == "presente" and not m._occupe, 30))
		m.partie._passe = true
		await attends(func(): return m.partie._etape == "compte", 5)
		m.partie._go()
		await attends(func(): return m.voile.k <= 0.0)
		var c: Combat = m.partie.c
		var h: HUD = m.partie.hud
		await att(0.3)
		touche(1, h.rect_bulle().get_center(), true); touche(1, h.rect_bulle().get_center(), false)
		await att(0.4)
		var ouverte := h.roue_ouverte
		touche(1, h._place_roue(1), true); touche(1, h._place_roue(1), false)
		await att(0.1)
		v("%s : bulle envoyée au doigt" % nom, ouverte and not h.roue_ouverte and c.joueur.stats.bulles == 1 and h.manche_g.i < 0)
		c.joueur.ia = IA.new(c.joueur, 0, 0.7)
		var d := Time.get_ticks_msec()
		if mo == "nuit": c.chene_pv = minf(c.chene_pv, 900.0)
		while c.phase == "jeu" and Time.get_ticks_msec() - d < 45000:
			for k in 12: if c.phase == "jeu": c.avancer(1.0 / 30.0)
			await get_tree().process_frame
		v("%s : la partie se finit (%d s de jeu)" % [nom, c.ecoule], c.phase != "jeu")
		v("%s : résultats" % nom, await attends(func(): return m.partie == null and m.menus.ecran == "resultats" and not m._occupe, 40))
		await attends(func(): return m.voile.k <= 0.0)
		var p: Dictionary = Sauve.p
		v("%s : gains enregistrés" % nom, p.graines > avant.graines and p.points > avant.points and p.habitues.size() >= 2 and (mo == "nuit" or p.parties == avant.parties + 1))
		v("%s : compteurs" % nom, Sauve.compteur("emote") > int(avant.compte.get("emote", 0)))
		print("     ", m.menus.gains, " place ", m.menus.resultat.place, " score ", m.menus.resultat.score)
		if i == 0 and mo != "brume":
			var gr := []
			for j in m.menus.resultat.joueurs:
				if j.equipe == 0 and j.habitue != "": gr.append(j.habitue)
			v("même équipe : bouton", await appuie("Même équipe"))
			v("même équipe : les mêmes", await attends(func(): return m.menus.ecran == "salon", 4) and m.menus._salle.equipes[0].slice(1).all(func(x): return gr.has(x.habitue)))
			await appuie("Annuler")
		else: await appuie("Continuer")
		v("%s : retour à l'accueil" % nom, await attends(func(): return m.menus.ecran == "accueil", 4))
		await att(0.4)
	print("BILAN ok=%d rates=%d" % [ok, ko])
	get_tree().quit(1 if ko else 0)
