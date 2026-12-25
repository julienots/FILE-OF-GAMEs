extends Node
## Économie et sauvegarde, sans image : migration 1.0, cosses, garantie, passe, boutique, cadeaux, succès, habitués.
var ok := 0
var ko := 0
func v(n: String, b: bool) -> void:
	if b: ok += 1
	else: ko += 1
	print("ok   " if b else "RATE ", n)
func _ready() -> void:
	var bak := {}
	for f in ["user://profil.json", "user://profil.json.bak"]:
		if FileAccess.file_exists(f): bak[f] = FileAccess.get_file_as_string(f)
	# une sauvegarde de la 1.0
	var vieux := {"version": 1, "nom": "Julien", "graines": 1234, "petales": {"braise": 300, "glouk": 40}, "record_petales": 350, "chemin": 10, "heros": ["braise", "pic", "mousse", "glouk", "motte"], "niveaux": {"braise": 7},
		"habillages": {"braise": [0, 1], "pic": [0, 1], "mousse": [0], "glouk": [0], "motte": [0]}, "porte": {"braise": 1}, "choix": "glouk", "mode": "nuit", "chapitre": 6, "entraine": true, "nuit_record": 9, "parties": 41, "victoires": 22, "serie": 1, "quetes": [], "jour": "",
		"reglages": {"musique": 0.4, "effets": 1.0, "vibration": false, "qualite": 2, "secousse": true, "gaucher": true, "auto_qualite": false}}
	var f := FileAccess.open("user://profil.json", FileAccess.WRITE); f.store_string(JSON.stringify(vieux)); f.close()
	if FileAccess.file_exists("user://profil.json.bak"): DirAccess.remove_absolute("user://profil.json.bak")
	Sauve.charger()
	var p: Dictionary = Sauve.p
	v("1.0 : rien de perdu", p.graines == 1234 and p.petales.braise == 300 and p.niveaux.braise == 7 and p.heros.size() == 6 and p.heros.has("clapet") and p.chemin == 11 and p.porte.braise == 1 and p.choix == "glouk" and p.mode == "nuit" and p.chapitre == 6 and p.nuit_record == 9 and p.reglages.gaucher and p.reglages.musique < 0.5)
	v("1.0 : cadeaux de bienvenue", p.version == 3 and p.ambre == 60 and p.cosses == [2, 1, 2] and p.courrier.size() >= 1 and Sauve.compteur("victoires") == 22)
	Sauve.sauver(); Sauve.charger()
	v("la migration ne se rejoue pas", Sauve.p.ambre == 60 and Sauve.p.cosses == [2, 1, 2] and Sauve.p.chemin == 11)
	for x in bak:
		var g := FileAccess.open(x, FileAccess.WRITE); g.store_string(bak[x]); g.close()
	if bak.is_empty(): DirAccess.remove_absolute("user://profil.json")
	Sauve.jetable = true
	# chances annoncées = chances tirées
	for k in 3:
		var n := {}
		var tot := 0
		for i in 6000:
			Sauve.p.garantie = 0
			Sauve.p.garantie_m = 0
			var h: Array = Donnees.ORDRE.duplicate()
			Sauve.p.heros = h
			Sauve.p.emotes = Saison.EMOTES_BASE.duplicate()
			for id in h: Sauve.p.habillages[id] = [0]
			var r := Sauve._tirage(k)
			var o: String = str(r[2]) if r.size() > 2 else ""
			var c: String = Donnees.HEROS[o].rarete if Donnees.HEROS.has(o) else str(r[0])
			n[c] = n.get(c, 0) + 1
			tot += 1
		var juste := true
		for c: String in Saison.CHANCES[k]:
			var att: float = Saison.CHANCES[k][c]
			var vu: float = 100.0 * n.get(c, 0) / tot
			if absf(vu - att) > 0.5 + 4.0 * sqrt(att * (100.0 - att) / tot): juste = false; print(c, " annoncé ", att, " vu ", vu)
		v("chances de %s conformes" % Saison.COSSES[k].nom, juste)
	# garantie
	Sauve.p = Sauve.neuf()
	Sauve.p.cosses = [200, 0, 0]
	var n2 := 0
	var leg := false
	while not leg and n2 < 200:
		n2 += 1
		for r in Sauve.ouvre_cosse(0):
			if r[0] == "heros" and Donnees.HEROS[r[1]].rarete == "legendaire": leg = true
			if r[0] == "heros" and Donnees.HEROS[r[1]].rarete == "mythique": v("aucun mythique avant la jauge dans une cosse simple", false)
	v("un légendaire en 100 cosses au plus (%d)" % n2, leg and n2 <= 100)
	v("la jauge repart", Sauve.p.garantie < 2)
	while Sauve.p.cosses[0] > 0 and not Sauve.p.heros.any(func(h): return Donnees.HEROS[h].rarete == "mythique"):
		n2 += 1
		Sauve.ouvre_cosse(0)
	v("un mythique en 200 cosses au plus (%d)" % n2, n2 <= Saison.GARANTIE_M and Sauve.p.heros.any(func(h): return Donnees.HEROS[h].rarete == "mythique") and Sauve.p.garantie_m < 2)
	v("chemin dans l'ordre", range(1, Donnees.CHEMIN.size()).all(func(i): return Donnees.CHEMIN[i][0] > Donnees.CHEMIN[i - 1][0]) and Donnees.CHEMIN.all(func(x): return x[1] != "heros" or Donnees.HEROS.has(x[2])))
	# une 2.0 au bout de son chemin reçoit ce qui s'y est ajouté
	Sauve.p = Sauve.neuf()
	Sauve.p.version = 2
	Sauve.p.chemin = 36
	Sauve._passe_en_trois()
	v("2.0 : chemin replacé, sept héros offerts", Donnees.CHEMIN[Sauve.p.chemin][0] == 10800 and Sauve.p.heros.size() == 10 and Sauve.p.cosses[2] == 1)
	v("héros gagné : jouable", Sauve.p.heros.all(func(h): return Sauve.p.habillages.has(h)))
	# passe
	Sauve.p = Sauve.neuf()
	Sauve.verifier_saison()
	Sauve.p.points = Saison.COUT_PALIER * Saison.PALIERS + 500
	v("passe : 30 paliers au plus", Sauve.palier_atteint() == 30)
	v("voie d'or fermée sans la payer", Sauve.prend_passe(0, true).is_empty())
	Sauve.p.ambre = 150
	v("150 d'ambre ouvrent la voie d'or", Sauve.paie("ambre", Saison.PRIX_OR) and Sauve.p.ambre == 0)
	Sauve.p.or = true
	var bon := true
	for i in 30:
		for o in [false, true]:
			if Sauve.prend_passe(i, o).is_empty() or Sauve.prend_passe(i, o).size(): bon = false
	v("chaque palier se prend une fois", bon)
	v("le légendaire de la saison est là", Sauve.possede(Saison.vedette(Sauve.p.saison)))
	v("ambre rendu par le passe d'or", Sauve.p.ambre >= 90)
	print("     passe complet : ambre %d, graines %d, cosses %s" % [Sauve.p.ambre, Sauve.p.graines, Sauve.p.cosses])
	for s in 12:
		for i in 30:
			for o in [false, true]:
				var r := Saison.palier(s, i, o)
				if r.size() != 2: bon = false
				if r[0] == "heros" and not Donnees.HEROS.has(r[1]): bon = false
				if r[0] == "emote" and not Saison.EMOTES.has(r[1]): bon = false
	v("les douze saisons sont remplies", bon)
	# saison suivante : rien n'est perdu
	Sauve.p = Sauve.neuf()
	Sauve.p.saison = Saison.numero() - 1
	Sauve.p.points = 60 * 5
	var gr: int = Sauve.p.graines
	Sauve.verifier_saison()
	v("fin de saison : récompenses rendues, passe remis à zéro", Sauve.p.graines > gr and Sauve.p.points == 0 and Sauve.p.saison == Saison.numero() and Sauve.p.courrier.size() == 1)
	# cadeau, boutique, succès
	v("cadeau du jour", Sauve.prend_cadeau().size() > 0 and Sauve.prend_cadeau().is_empty())
	Sauve.p.graines = 5000
	Sauve.p.ambre = 5000
	for j in 60:
		for o in Saison.boutique(20000 + j):
			if o.size() != 4 or o[3] <= 0: bon = false
			if o[0] == "heros" and Sauve.possede(o[1]): bon = false
	v("soixante boutiques valides", bon)
	var of := Saison.boutique(Saison.jour())
	v("une offre s'achète une fois", Sauve.prend_offre(1).size() > 0 and Sauve.prend_offre(1).is_empty())
	Sauve.p.compte = {"ko": 5000}
	var su: Dictionary = Saison.SUCCES.filter(func(x): return x.id == "ko")[0]
	for i in 3: bon = bon and Sauve.prend_succes(su).size() > 0
	v("succès en trois étages, titre au bout", bon and Sauve.p.titres.has("terreur") and Sauve.prend_succes(su).is_empty())
	v("tous les titres existent", Saison.SUCCES.all(func(x): return Saison.TITRES.has(x.titre)))
	for x in Saison.SUCCES: bon = bon and ResourceLoader.exists("res://ui/ico/%s.svg" % x.ico)
	for x in Saison.EMOTES: bon = bon and ResourceLoader.exists("res://ui/ico/e_%s.svg" % x)
	v("toutes les icônes existent", bon)
	# habitués
	v("quarante habitués", Habitues.TOUS.size() == 40)
	for h in Habitues.TOUS:
		bon = bon and Habitues.CARACTERES.has(Habitues.TOUS[h][2]) and Habitues.MOTS.has(Habitues.TOUS[h][4]) and Donnees.HEROS.has(Habitues.TOUS[h][1][0]) and Donnees.HEROS.has(Habitues.TOUS[h][1][1])
		for q in Habitues.EMOTES: bon = bon and (q == "attend" or Habitues.mot(h, q) != "")
		for e in Habitues.EMOTES.values(): for y in e: bon = bon and Saison.EMOTES.has(y)
	v("habitués complets", bon)
	var vus := {}
	for m in Donnees.ORDRE_MODES:
		for i in 40:
			var r := Rencontre.regle("braise", m)
			var ids := []
			for eq in r.equipes:
				var hs := []
				for x in eq:
					if x.has("habitue"): ids.append(x.habitue); vus[x.habitue] = true
					hs.append(x.id)
				for x in hs: if hs.count(x) > 1: bon = false
			for x in ids: if ids.count(x) > 1: bon = false
			if ids.size() != (2 if m == "nuit" else 5): bon = false
	v("rencontres sans doublon", bon)
	v("on croise presque tout le monde (%d)" % vus.size(), vus.size() >= 34)
	var gp := Rencontre.regle("braise", "noix", "", ["h02", "h07"])
	v("même équipe gardée", gp.equipes[0][1].habitue == "h02" and gp.equipes[0][2].habitue == "h07")
	print("BILAN ok=%d rates=%d" % [ok, ko])
	get_tree().quit(1 if ko else 0)
