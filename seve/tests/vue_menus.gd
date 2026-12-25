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
	Sauve.p.reglages.qualite = 0 if OS.has_environment("LEGER") else 1
	Sauve.p.reglages.auto_qualite = false
	Sauve.p.ambre = 135
	Sauve.p.cosses = [2, 0, 1]
	Sauve.p.points = 640
	Sauve.p.garantie = 37
	Sauve.p.parties = 21
	Sauve.p.compte = {"parties": 21, "victoires": 13, "ko": 74, "depot": 160, "but": 5, "couronne": 38, "v_brume": 2, "emote": 22, "cosses": 3, "fruit": 12}
	Sauve.p.titres = ["buteur"]
	Sauve.p.titre = "buteur"
	Sauve.note_habitue("h02", true, true)
	Sauve.note_habitue("h02", true, true)
	Sauve.note_habitue("h02", false, false)
	Sauve.ecrit_courrier("h02", "On a gagné 2 fois ensemble. On remet ça ? Je t'ai gardé une part de tarte aux myrtilles, elle est sur la souche.")
	Sauve.ecrit_courrier("", "La forêt s'est réveillée. Tes héros, tes graines et tes pétales sont là. On t'a laissé quatre cosses et un peu d'ambre.")
	var m: Main = load("res://main.tscn").instantiate()
	add_child(m)
	m.menus.lance.disconnect(m.lancer)
	while m.vitrine == null or m.voile.k > 0.0: await get_tree().process_frame
	for s in a[1].split(","):
		var q := s.split(":")
		var me: Ecrans = m.menus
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
				var mo := q[1] if q.size() > 1 else "floraison"
				for i in 6:
					var x: Dictionary = l[i].stats
					x.merge({"buts": 1 + i % 2, "couronnes": 9 - i, "fruits": i, "tenu": 31.0 - i * 4, "bulles": 0})
					l[i]["place"] = i + 1
					l[i]["habitue"] = "" if i == 0 else Habitues.TOUS.keys()[i * 5]
					if i: l[i].nom = Habitues.pseudo(l[i].habitue)
					if mo == "brume": l[i].equipe = i
					if i: l[i].id = Donnees.ORDRE[i + 5]
				if q.size() > 2: l[2]["vrai"] = true; l[4]["vrai"] = true; Salon.creer(m, "K7PXA4", mo)
				me.resultat = {"en_ligne": q.size() > 2, "gagnant": 0, "score": [55, 41], "mode": mo, "joueurs": l, "vague": 6, "points": 0, "place": 1}
				me.gains = {"petales": 10, "graines": 42, "serie": 3, "points": 80, "premiere": true, "cosse": mo == "brume"}
			"salon": me._salle = Rencontre.regle("braise", q[1])
			"enligne": if q.size() > 1: me._voisins = {"A": {"nom": "Léa", "n": 2, "mode": "noix", "code": "ABCDE", "ip": "1", "port": 1, "vu": -9.0}, "B": {"nom": "Tom", "n": 1, "mode": "brume", "code": "ABCDF", "ip": "1", "port": 1, "vu": -9.0}}
			"code": me._saisi = "K7P"
			"reunion":
				var so := Salon.creer(m, "K7PXA4", q[1], q.size() > 2 and q[2] == "rapide")
				so.attente = 11.0
				var nb := 3 if q[1] == "nuit" else 6
				for i in [1, 3, 4]:
					if i < nb: so.places[i] = {"id": 100 + i, "nom": ["", "Léa", "", "Tom", "Mehdi"][i], "heros": ["", "luce", "", "orage", "selene"][i], "hab": 0, "pret": i != 4, "jeton": "abcdefgh%d" % i, "lien": 60 * i}
				so._t_etat = 99.0
				me._suis(so)
				so.derniers.append({"i": 1, "e": "rire", "t": -1.0})
			"profil": me._ong = q[1]; me._hab = "h02" if q.size() > 2 else ""
		me.pile.clear()
		if q[0] == "offre":
			me.va("accueil")
			me._offre([[0, "heros", q[1]]], func(): pass)
		elif q[0] == "ouvrir":
			me.va("cosses")
			Sauve.p.cosses = [2, 2, 2]
			me._ouvrir(int(q[1]))
			# trois touches, puis des vues avant, pendant et après que la cosse cède
			var ou: Control = me.get_child(me.get_child_count() - 1)
			var k := int(q[1])
			await get_tree().create_timer(0.5).timeout
			for i in 5:
				if i < 3:
					var ev := InputEventMouseButton.new()
					ev.pressed = true
					ev.button_index = MOUSE_BUTTON_LEFT
					ou.gui_input.emit(ev)
				await get_tree().create_timer([0.3, 0.5, [0.8, 1.2, 1.6][k], 0.55, 0.35][i]).timeout
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s_ouvrir_%d_%d.jpg" % [a[0], k, i], 0.9)
		else: me.va(q[0])
		for i in 2: await get_tree().process_frame
		await get_tree().create_timer(3.2 if q[0] == "salon" else 5.5 if q[0] == "offre" else 1.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s_%s.jpg" % [a[0], "_".join(q)], 0.9)
		if q[0] == "offre": m.menus.get_child(-1).queue_free(); m.menus._bloque = false
	get_tree().quit()
