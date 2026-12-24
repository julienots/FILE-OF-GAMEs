class_name Rencontre
## Qui joue ce soir : compose une partie avec des habitués proches du niveau du joueur.

static func arene_du_moment(mode: String) -> String:
	if mode == "nuit": return "chene"
	var l: Array = Donnees.ROTATION.filter(func(x): return ResourceLoader.exists("res://data/arenes/%s.json" % x) or FileAccess.file_exists("res://data/arenes/%s.json" % x))
	return l[(int(Sauve.p.parties) + Donnees.ORDRE_MODES.find(mode) * 2) % l.size()]

static func difficulte(id: String) -> float:
	if Sauve.p.parties < 2: return 0.05
	# chaque série de victoires corse un peu, chaque série de défaites adoucit
	return clampf(0.12 + Sauve.petales(id) / 260.0 + 0.03 * mini(5, Sauve.p.serie), 0.1, 0.92)

## n habitués différents, de préférence du même niveau que le joueur, parfois une vieille connaissance.
static func _invites(n: int, sauf: Array) -> Array:
	var moi := Sauve.total()
	var l: Array = []
	for h: String in Habitues.TOUS:
		if sauf.has(h): continue
		var e: float = absf(Sauve.petales_habitue(h) - (150.0 + moi * 0.7)) / 300.0
		var poids := 0.25 + 1.0 / (0.6 + e * e) + (0.5 if Sauve.p.habitues.has(h) else 0.0)
		l.append([h, pow(randf(), 1.0 / poids)])
	l.sort_custom(func(a, b): return a[1] > b[1])
	return l.slice(0, n).map(func(x): return x[0])

static func _fiche(h: String, dif: float, niv: int, pris: Array) -> Dictionary:
	var f: Array = Habitues.TOUS[h]
	var id := ""
	for x: String in f[1]:
		if not pris.has(x) and randf() < 0.75: id = x; break
	if id == "": id = Donnees.ORDRE.filter(func(x): return not pris.has(x)).pick_random()
	pris.append(id)
	var hab := absi(hash(h + id)) % 5
	var force: float = f[3] * (0.3 if Sauve.p.parties < 3 else 1.0)
	return {"id": id, "habillage": hab if hab < 3 else 0, "niveau": clampi(niv + randi_range(-1, 1), 1, Donnees.NIVEAU_MAX), "nom": f[0], "habitue": h, "adresse": clampf(dif + force + randf_range(-0.05, 0.05), 0.0, 1.0)}

## groupe : habitués qui restent avec le joueur
static func regle(id: String, mode: String, arene := "", groupe: Array = []) -> Dictionary:
	var dif := difficulte(id)
	var niv := Sauve.niveau(id)
	var moi := {"id": id, "habillage": Sauve.porte(id), "niveau": niv, "nom": Sauve.p.nom, "humain": true}
	if arene == "": arene = arene_du_moment(mode)
	var r := {"mode": mode, "arene": arene, "difficulte": dif, "rapide": true}
	if mode == "brume":
		var pris := [id]
		r["equipes"] = [[moi]]
		for h in _invites(5, []): r.equipes.append([_fiche(h, dif, niv, pris)])
	else:
		var l := _invites(5, groupe)
		var pris := [id]
		var a := [moi]
		for i in 2: a.append(_fiche(groupe[i] if i < groupe.size() else l.pop_back(), clampf(dif + 0.12, 0.2, 0.85), niv, pris))
		r["equipes"] = [a]
		if mode != "nuit":
			var pris2 := []
			var e := []
			for i in 3: e.append(_fiche(l[i], dif, niv, pris2))
			r.equipes.append(e)
	if mode == "nuit": r.difficulte = 0.35
	else: r["duree"] = Donnees.MODES[mode].duree
	return r
