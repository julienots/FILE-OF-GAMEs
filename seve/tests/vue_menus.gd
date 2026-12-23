extends Node
## Images des menus. vue_menus sortie ecran1,ecran2,... ; ecran:arg pour préciser.
func _ready() -> void:
	Sauve.jetable = true
	var a := OS.get_cmdline_user_args()
	Sauve.p = Sauve.neuf()
	Sauve.p.nom = "Julien"
	Sauve.p.entraine = true
	Sauve.p.graines = 640
	Sauve.p.petales = {"braise": 74, "pic": 31, "mousse": 48}
	Sauve.p.record_petales = 153
	Sauve.p.chemin = 5
	Sauve.p.chapitre = 4
	Sauve.p.nuit_record = 7
	Sauve.p.serie = 3
	Sauve.p.heros = ["braise", "pic", "mousse", "glouk", "motte"]
	Sauve.p.habillages = {"braise": [0, 1], "pic": [0], "mousse": [0], "glouk": [0], "motte": [0]}
	Sauve.p.niveaux = {"braise": 4}
	Sauve.p.jour = ""
	Sauve.verifier_jour()
	Sauve.p.quetes[0].fait = Sauve.p.quetes[0].n
	Sauve.p.quetes[1].fait = 3
	var m: Main = load("res://main.tscn").instantiate()
	add_child(m)
	while m.vitrine == null or m.voile.k > 0.0: await get_tree().process_frame
	for s in a[1].split(","):
		var q := s.split(":")
		var me := m.menus
		match q[0]:
			"heros": me.choisi = q[1] if q.size() > 1 else "braise"
			"chapitre": me.chapitre = int(q[1])
			"dialogue": me._dial = Donnees.CHAPITRES[int(q[1])].avant; me._suite = func(): pass
			"resultats":
				var st := {"degats": 23400, "soins": 0, "ko": 6, "morts": 2, "depots": 18, "vols": 2, "supers": 3, "cosses": 2}
				var l := []
				for i in 6:
					var x := st.duplicate()
					x.depots = 18 - i * 3
					x.ko = i
					l.append({"id": Donnees.ORDRE[i], "nom": ["Julien", "Ronce", "Tilleul", "Houx", "Sauge", "Orme"][i], "equipe": i / 3, "humain": i == 0, "habillage": 0, "stats": x})
				me.resultat = {"gagnant": 0, "score": [55, 41], "mode": "floraison", "joueurs": l, "vague": 0, "points": 0}
				me.gains = {"petales": 10, "graines": 42, "serie": 3}
		me.pile.clear()
		if q[0] == "offre":
			me.va("accueil")
			me._offre([[0, "heros", q[1]]], func(): pass)
		else: me.va(q[0])
		for i in 2: await get_tree().process_frame
		await get_tree().create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s_%s.jpg" % [a[0], q[0]], 0.9)
	get_tree().quit()
