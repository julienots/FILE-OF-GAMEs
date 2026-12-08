extends RefCounted
## Les agents qui ajoutent du contenu au monde quand le Fondateur n'est pas là.
## Ce sont des agents à règles, entièrement hors ligne et déterministes : chacun a un rôle,
## lit l'état du monde et y écrit (légendes, œuvres, fêtes, noms de lieux, réparations).
## Chaque agent tient un journal consultable dans l'interface.

const T = preload("res://demeure/narrative/textes.gd")
const Names = preload("res://demeure/core/names.gd")

static func run_year(w) -> void:
	scribe(w)
	maconne(w)
	conteur(w)
	cartographe(w)
	var fixes := ravaudeur(w, true)
	for f in fixes:
		w.agent_note("ravaudeur", f)

# --------------------------------------------------------------- Le Scribe
## Choisit l'événement le plus marquant de l'année ; s'il est assez fort, il en fait une légende.
static func scribe(w) -> void:
	var best: Array = []
	for n in w.year_notes:
		if best.is_empty() or int(n[0]) > int(best[0]):
			best = n
	var year: int = w.month / 12 + 1
	if not best.is_empty() and int(best[0]) >= 4 and String(best[2]) != "fondateur":
		var titles := {"guerre": "La guerre de l'an %d", "schisme": "La séparation de l'an %d", "extinction": "Le silence de l'an %d",
			"conquete": "La chute de l'an %d", "bouture": "Les navires de l'an %d", "siecle": "Le centième hiver", "graine": "La Graine"}
		var title: String = titles.get(String(best[2]), "L'année %d")
		if "%d" in title:
			title = title % year
		var write := String(best[1])
		var lettered := false
		for c in w.alive_cultures():
			if "ecriture" in c["techs"]:
				lettered = true
		if not lettered:
			write += " Personne ne savait encore écrire : on l'a chanté, et le chant a changé un peu à chaque fois."
		w.legends.append({"m": w.month, "title": title, "t": write, "by": "scribe"})
		w.agent_note("scribe", "a fait une légende : %s" % title)
	if year % 10 == 0 and year > 0:
		var pop: int = w.population()
		var tn: int = w.alive_towns().size()
		var cn: int = w.alive_cultures().size()
		w.add("decennie", "Fin de la %s décennie : %d âmes, %d villes, %d peuple%s." % ["1re" if year == 10 else "%de" % (year / 10), pop, tn, cn, "s" if cn > 1 else ""], -1, -1, 1)
		w.agent_note("scribe", "a dressé le bilan de la décennie (%d âmes)." % pop)

# --------------------------------------------------------------- La Maçonne
## Bâtit une œuvre dans une ville prospère qui n'a rien construit depuis longtemps.
static func maconne(w) -> void:
	var candidates: Array = []
	for t in w.alive_towns():
		if float(t["p"]) >= 110.0 and int(w.month) - int(t.get("last_work", -1000)) >= 180:
			candidates.append(t)
	if candidates.is_empty() or w.rng.randf() > 0.55:
		return
	candidates.sort_custom(func(a, b): return float(a["p"]) > float(b["p"]))
	var t: Dictionary = candidates[0]
	var c: Dictionary = w.culture(int(t["c"]))
	var x := int(t["x"])
	var y := int(t["y"])
	var at_war := false
	for key in w.relations:
		if w.relations[key]["s"] == "guerre" and str(int(c["id"])) in String(key).split(":"):
			at_war = true
	var built := {}
	for wk in w.works:
		if int(wk.get("town", -1)) == int(t["id"]):
			built[wk["k"]] = true
	var options: Array = []
	for o in T.WORKS:
		if built.has(o[0]):
			continue
		if o[2] != "" and not (o[2] in c["techs"]):
			continue
		if o[3] == "river" and w.river[w.idx(x, y)] != 1 and not w.is_coastal(x, y):
			continue
		if o[3] == "coast" and not w.is_coastal(x, y):
			continue
		if o[3] == "war" and not at_war:
			continue
		options.append(o)
	if options.is_empty():
		return
	var o: Array = options[w.rng.randi() % options.size()]
	var name := "%s de %s" % [Names.cap(String(o[1])), t["n"]]
	if w.rng.randf() < 0.4:
		name = "%s %s" % [Names.cap(String(o[1])), Names.person(c["lang"], w.rng)]
	var ox := clampi(x + w.rng.randi_range(-1, 1), 0, w.W - 1)
	var oy := clampi(y + w.rng.randi_range(-1, 1), 0, w.H - 1)
	if w.is_water(w.idx(ox, oy)):
		ox = x
		oy = y
	w.works.append({"id": w._new_id(), "k": o[0], "n": name, "x": ox, "y": oy, "m": w.month, "by": "maconne", "town": t["id"]})
	t["last_work"] = w.month
	var verb := "s'élèvent" if name.begins_with("Les ") else "s'élève"
	if String(t["n"]) in name:
		w.add("oeuvre", "%s %s désormais." % [name, verb], x, y, 2)
	else:
		w.add("oeuvre", "%s %s désormais à %s." % [name, verb, t["n"]], x, y, 2)
	w.agent_note("maconne", "a bâti %s." % name)

# --------------------------------------------------------------- Le Conteur
## Invente des fêtes, des proverbes et des mythes du Fondateur (ou de son oubli).
static func conteur(w) -> void:
	if w.rng.randf() > 0.3:
		return
	var ac: Array = w.alive_cultures()
	if ac.is_empty():
		return
	var c: Dictionary = ac[w.rng.randi() % ac.size()]
	var towns: Array = w.towns_of(int(c["id"]))
	if towns.is_empty():
		return
	var t: Dictionary = towns[w.rng.randi() % towns.size()]
	var feasts: Array = c["feasts"]
	var roll: float = w.rng.randf()
	if roll < 0.4 and feasts.size() < 4:
		var noun: String = T.FEAST_NOUNS[w.rng.randi() % T.FEAST_NOUNS.size()]
		var feast := "Fête des %s" % noun
		if feast in feasts:
			return
		feasts.append(feast)
		w.add("fete", "Les %s célèbrent désormais la %s, chaque année au mois de %s." % [c["n"], feast, T.MONTHS[w.rng.randi() % 12]], t["x"], t["y"], 2)
		w.agent_note("conteur", "a inventé la %s pour les %s." % [feast, c["n"]])
	elif roll < 0.7:
		var mem := float(w.founder["memory"])
		var pool: Array = T.FOUNDER_MYTHS_HIGH if mem >= 40.0 else T.FOUNDER_MYTHS_LOW
		var fete: String = String(feasts[0]).replace("Fête des ", "") if feasts.size() > 0 else "Cernes"
		var text := T.fmt(pool[w.rng.randi() % pool.size()], {"peuple": c["n"], "ville": t["n"], "fete": fete})
		w.legends.append({"m": w.month, "title": "Ce qu'on dit du Fondateur", "t": text, "by": "conteur"})
		w.agent_note("conteur", "a raconté le Fondateur aux %s (souvenir %d)." % [c["n"], int(mem)])
	else:
		var text := T.fmt(T.PROVERBS[w.rng.randi() % T.PROVERBS.size()], {"peuple": c["n"]})
		w.add("proverbe", text, -1, -1, 1)
		w.agent_note("conteur", "a mis un proverbe dans la bouche des %s." % c["n"])

# --------------------------------------------------------------- Le Cartographe
## Nomme une région (mer, forêt, monts, marais) dès qu'une ville vit à proximité.
static func cartographe(w) -> void:
	var kinds := {"mer": ["Mer", "Golfe", "Baie"], "foret": ["Forêt", "Bois", "Sylve"],
		"monts": ["Monts", "Cimes", "Crêtes"], "marais": ["Marais", "Palus", "Mouillères"]}
	var named := 0
	for r in w.regions:
		if named >= 2:
			return
		var key := str(int(r["id"]))
		if w.region_names.has(key):
			continue
		var near := {}
		var bd := INF
		for t in w.alive_towns():
			var d := Vector2(int(t["x"]) - int(r["x"]), int(t["y"]) - int(r["y"])).length()
			if d < bd:
				bd = d
				near = t
		if near.is_empty() or bd > 9.0:
			continue
		var c: Dictionary = w.culture(int(near["c"]))
		var arr: Array = kinds[r["k"]]
		var base: String = arr[w.rng.randi() % arr.size()]
		var word := Names.cap(Names.word(c["lang"], w.rng, 2))
		var name := "%s %s" % [base, word] if w.rng.randf() < 0.5 else "%s de %s" % [base, word]
		if base in ["Monts", "Cimes", "Crêtes", "Mouillères"]:
			name = "%s %s" % [base, Names.cap(Names.word(c["lang"], w.rng, 1) + "ines")]
		w.region_names[key] = name
		named += 1
		w.add("carte", "Les %s ont nommé %s." % [c["n"], name], r["x"], r["y"], 1)
		w.agent_note("cartographe", "a porté %s sur la carte." % name)

# --------------------------------------------------------------- Le Ravaudeur
## Vérifie les invariants du monde et recoud ce qui est déchiré. Renvoie la liste des réparations.
## Appelé chaque année, au chargement, et à la demande depuis les options.
static func ravaudeur(w, repair: bool) -> Array:
	var fixes: Array = []
	if w.month < 0:
		fixes.append("a remis l'horloge du monde à zéro (mois négatif).")
		if repair:
			w.month = 0
	w.founder["essence"] = clampi(int(w.founder.get("essence", 0)), 0, 5)
	var mem := float(w.founder.get("memory", 50.0))
	if is_nan(mem) or mem < 0.0 or mem > 100.0:
		fixes.append("a recousu le souvenir du Fondateur.")
		w.founder["memory"] = 50.0 if is_nan(mem) else clampf(mem, 0.0, 100.0)
	# identifiants uniques et compteur
	var seen := {}
	var maxid := 0
	for list in [w.cultures, w.towns, w.works]:
		for e in list:
			if not (e is Dictionary):
				continue
			maxid = maxi(maxid, int(e.get("id", 0)))
	var cleaned_c: Array = []
	for c in w.cultures:
		if not (c is Dictionary) or not c.has("id"):
			fixes.append("a retiré un peuple sans nom de la mémoire.")
			continue
		for k in ["n", "col", "lang", "val", "techs", "feasts", "alive", "f"]:
			if not c.has(k):
				fixes.append("a recousu un fil manquant (%s) des %s." % [k, c.get("n", "?")])
				c[k] = {"n": "Égarés", "col": "777777", "lang": Names.make_language(w.rng), "val": w.random_values(),
					"techs": [], "feasts": [], "alive": true, "f": w.month}[k]
		for vk in T.VALUES:
			if not c["val"].has(vk) or is_nan(float(c["val"][vk])):
				c["val"][vk] = 0.5
				fixes.append("a rendu aux %s une valeur perdue." % c["n"])
		var tt: Array = []
		for tech in c["techs"]:
			if T.tech_name(String(tech)) != String(tech) and not tech in tt:
				tt.append(String(tech))
		if tt.size() != c["techs"].size():
			fixes.append("a remis en ordre les savoirs des %s." % c["n"])
			c["techs"] = tt
		cleaned_c.append(c)
	if repair:
		w.cultures = cleaned_c
	var cids := {}
	for c in w.cultures:
		cids[int(c["id"])] = c
	var cleaned_t: Array = []
	for t in w.towns:
		if not (t is Dictionary) or not t.has("id") or not t.has("x") or not t.has("y"):
			fixes.append("a effacé une ville sans emplacement.")
			continue
		if seen.has(int(t["id"])):
			maxid += 1
			fixes.append("a donné un nouveau numéro à %s (doublon)." % t.get("n", "?"))
			t["id"] = maxid
		seen[int(t["id"])] = true
		for k in ["n", "p", "cap", "c", "f", "d", "dm", "mood", "alive", "last_col", "last_work"]:
			if not t.has(k):
				fixes.append("a recousu un fil manquant (%s) de %s." % [k, t.get("n", "?")])
				t[k] = {"n": "Sans-Nom", "p": 10.0, "cap": 60.0, "c": -1, "f": w.month, "d": "Personne", "dm": w.month,
					"mood": 0.5, "alive": true, "last_col": -100, "last_work": -1000}[k]
		var p := float(t["p"])
		if is_nan(p) or is_inf(p) or p < 0.0:
			fixes.append("a recompté les habitants de %s." % t["n"])
			t["p"] = 10.0
		if t["alive"] and not cids.has(int(t["c"])):
			var host := {}
			var bd := INF
			for o in w.towns:
				if o is Dictionary and o.get("alive", false) and cids.has(int(o.get("c", -1))):
					var d := Vector2(int(o["x"]) - int(t["x"]), int(o["y"]) - int(t["y"])).length()
					if d < bd:
						bd = d
						host = cids[int(o["c"])]
			if host.is_empty():
				host = w.new_culture(Names.make_language(w.rng), w.random_values())
				host["n"] = "Égarés"
				cids[int(host["id"])] = host
				maxid = maxi(maxid, int(host["id"]))
			t["c"] = int(host["id"])
			fixes.append("a rattaché %s, ville orpheline, aux %s." % [t["n"], host["n"]])
		var x := int(t["x"])
		var y := int(t["y"])
		if not w.inside(x, y) or (t["alive"] and w.is_water(w.idx(x, y))):
			var spot := _nearest_land(w, x, y)
			fixes.append("a ramené %s sur la terre ferme." % t["n"])
			t["x"] = spot.x
			t["y"] = spot.y
		cleaned_t.append(t)
	if repair:
		w.towns = cleaned_t
	# routes et relations vers des disparus
	var alive_ids := {}
	for t in w.towns:
		if t["alive"]:
			alive_ids[int(t["id"])] = true
	var r2: Array = w.routes.filter(func(r): return r is Array and r.size() >= 3 and alive_ids.has(int(r[0])) and alive_ids.has(int(r[1])))
	if r2.size() != w.routes.size():
		fixes.append("a effacé %d route%s qui menaient nulle part." % [w.routes.size() - r2.size(), "s" if w.routes.size() - r2.size() > 1 else ""])
		if repair:
			w.routes = r2
	for key in w.relations.keys():
		var ab := String(key).split(":")
		var ok := ab.size() == 2 and cids.has(int(ab[0])) and cids.has(int(ab[1])) and w.relations[key] is Dictionary
		if ok:
			ok = cids[int(ab[0])]["alive"] and cids[int(ab[1])]["alive"]
		if not ok and repair:
			w.relations.erase(key)
	# peuple sans ville vivante = éteint
	for c in w.cultures:
		if c["alive"] and w.towns_of(int(c["id"])).is_empty() and w.planted:
			c["alive"] = false
			fixes.append("a constaté que les %s n'avaient plus de foyer." % c["n"])
	for list in [w.cultures, w.towns, w.works]:
		for e in list:
			maxid = maxi(maxid, int(e.get("id", 0)))
	if w.next_id <= maxid:
		fixes.append("a remis le compteur des noms en avance (%d → %d)." % [w.next_id, maxid + 1])
		w.next_id = maxid + 1
	# soin : la forêt reprend les champs abandonnés
	if repair and w.cleared.size() > 0:
		var back := 0
		for i in w.cleared.keys():
			if back >= 4:
				break
			if w.nearest_town_dist(int(i) % w.W, int(i) / w.W) > 4.5 and w.rng.randf() < 0.3:
				w.cleared.erase(i)
				back += 1
		if back > 0:
			w.agent_note("ravaudeur", "a laissé la forêt reprendre %d champ%s abandonné%s." % [back, "s" if back > 1 else "", "s" if back > 1 else ""])
	return fixes

static func _nearest_land(w, x: int, y: int) -> Vector2i:
	x = clampi(x, 0, w.W - 1)
	y = clampi(y, 0, w.H - 1)
	for r in range(0, 40):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var nx := x + dx
				var ny := y + dy
				if w.inside(nx, ny) and w.can_settle(nx, ny):
					return Vector2i(nx, ny)
	return Vector2i(x, y)
