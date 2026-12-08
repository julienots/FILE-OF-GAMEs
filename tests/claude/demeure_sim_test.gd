extends SceneTree
## « Ce qui demeure » : tests de la simulation, sans écran.
## Déterminisme, siècle complet (invariants et durée), actes du Fondateur, Ravaudeur,
## sauvegarde qui se répare, boutures, horloge hors ligne.
const World = preload("res://demeure/sim/world.gd")
const Agents = preload("res://demeure/sim/agents.gd")
const Store = preload("res://demeure/core/store.gd")
const Clock = preload("res://demeure/core/clock.gd")
const Bouture = preload("res://demeure/sim/bouture.gd")

var checks := 0
var failures := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("ÉCHEC : ", what)
	else:
		print("ok : ", what)

static func norm(d: Dictionary) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(d)), "", true)

func _init() -> void:
	_run.call_deferred()

func planted_world(seed: int) -> Object:
	var w := World.new()
	w.generate(seed, "Essai")
	for y in range(10, 50):
		for x in range(20, 76):
			if w.can_settle(x, y) and w.land_biome(w.idx(x, y)) == 3 and w.site_score(x, y, 10) > 25:
				w.plant(x, y)
				return w
	for i in w.W * w.H:
		if w.can_settle(i % w.W, i / w.W):
			w.plant(i % w.W, i / w.W)
			return w
	return w

func invariants(w) -> String:
	for t in w.towns:
		if t["alive"]:
			if w.is_water(w.idx(int(t["x"]), int(t["y"]))):
				return "%s dans l'eau" % t["n"]
			if float(t["p"]) < 0.0 or is_nan(float(t["p"])):
				return "population invalide à %s" % t["n"]
			if w.culture(int(t["c"])).is_empty():
				return "%s sans peuple" % t["n"]
	for r in w.routes:
		if not w.town(int(r[0])).get("alive", false) or not w.town(int(r[1])).get("alive", false):
			return "route vers une ville morte"
	return ""

func _run() -> void:
	# --- terrain
	var w := World.new()
	w.generate(1234, "Essai")
	var water := 0
	var kinds := {}
	for i in w.W * w.H:
		if w.is_water(i):
			water += 1
		kinds[int(w.biome[i])] = true
	var ratio := float(water) / (w.W * w.H)
	check(ratio > 0.3 and ratio < 0.65, "mer et terre équilibrées (%.2f d'eau)" % ratio)
	check(kinds.size() >= 6, "au moins six biomes (%d)" % kinds.size())
	check(w.regions.size() >= 3, "régions à nommer (%d)" % w.regions.size())
	check(w.plant(0, 0) != "", "on ne plante pas dans les abysses du coin")

	# --- déterminisme
	var a = planted_world(77)
	var b = planted_world(77)
	for i in 240:
		a.tick()
		b.tick()
	check(JSON.stringify(a.to_dict()) == JSON.stringify(b.to_dict()), "même graine, même histoire sur 20 ans")

	# --- un siècle entier
	var seeds := [11, 2026, 909]
	for s in seeds:
		var c = planted_world(s)
		var t0 := Time.get_ticks_msec()
		var bad := ""
		for m in 1260:
			c.tick()
			if m % 60 == 0:
				var inv := invariants(c)
				if inv != "" and bad == "":
					bad = "mois %d : %s" % [m, inv]
		var ms := Time.get_ticks_msec() - t0
		print("graine %d : %d âmes, %d villes vivantes, %d peuples, %d œuvres, %d légendes, %d entrées, %d ms" % [s, c.population(), c.alive_towns().size(), c.alive_cultures().size(), c.works.size(), c.legends.size(), c.ev_total, ms])
		check(bad == "", "graine %d : invariants tenus pendant 105 ans %s" % [s, bad])
		check(c.alive_towns().size() >= 6, "graine %d : le monde s'est peuplé (%d villes)" % [s, c.alive_towns().size()])
		check(c.legends.size() >= 3 and c.region_names.size() >= 2, "graine %d : les agents ont écrit et nommé" % s)
		check(ms < 30000, "graine %d : un siècle se rattrape en moins de 30 s (%d ms)" % [s, ms])
		check(c.age_over(), "graine %d : l'Âge sans Fondateur est atteint" % s)
		check(c.act_law("paix") != "", "graine %d : après cent ans, le Fondateur ne peut plus agir" % s)
		var agents_busy := 0
		for k in ["scribe", "maconne", "conteur", "cartographe"]:
			if int(c.agents_log.get(k, {}).get("n", 0)) > 0:
				agents_busy += 1
		check(agents_busy >= 3, "graine %d : au moins trois agents ont contribué (%d)" % [s, agents_busy])

	# --- actes du Fondateur
	var f = planted_world(5)
	var t0: Dictionary = f.alive_towns()[0]
	var ess := int(f.founder["essence"])
	check(f.act_bless(int(t0["x"]), int(t0["y"])) == "", "bénir une terre")
	check(int(f.founder["essence"]) == ess - 1, "la bénédiction coûte une goutte")
	var techs := int(f.culture(int(t0["c"]))["techs"].size())
	check(f.act_dream(int(t0["id"])) == "", "envoyer un songe")
	check(f.culture(int(t0["c"]))["techs"].size() == techs + 1, "le songe apporte un savoir")
	check(f.act_stone(int(t0["x"]), int(t0["y"])) != "", "plus assez d'Essence pour une pierre")
	for i in 36:
		f.tick()
	check(int(f.founder["essence"]) >= 3, "l'Essence revient avec les années (%d)" % int(f.founder["essence"]))
	check(f.act_stone(int(t0["x"]), int(t0["y"])) == "", "dresser une pierre")
	check(f.act_appease() != "", "apaiser sans guerre est refusé")

	# --- Ravaudeur
	var r = planted_world(42)
	for i in 300:
		r.tick()
	var victim: Dictionary = r.alive_towns()[0]
	victim["p"] = NAN
	victim["c"] = 9999
	victim.erase("mood")
	var wet := -1
	for i in r.W * r.H:
		if r.is_water(i):
			wet = i
			break
	var other: Dictionary = r.alive_towns()[1]
	other["x"] = wet % r.W
	other["y"] = wet / r.W
	r.routes.append([123456, 654321, false])
	r.next_id = 1
	r.founder["memory"] = NAN
	var fixes: Array = Agents.ravaudeur(r, true)
	print("réparations : ", fixes)
	check(fixes.size() >= 6, "le Ravaudeur voit les déchirures (%d)" % fixes.size())
	check(invariants(r) == "", "après réparation, le monde est cohérent : %s" % invariants(r))
	check(Agents.ravaudeur(r, true).filter(func(x): return not "forêt" in x).is_empty(), "une seconde passe ne trouve plus rien")
	for i in 120:
		r.tick()
	check(invariants(r) == "", "le monde réparé continue de vivre")

	# --- sauvegarde qui se répare
	var st := Store.new("user://demeure_test_store")
	st.wipe()
	var s1 = planted_world(9)
	for i in 50:
		s1.tick()
	check(st.save(s1.to_dict()), "première sauvegarde")
	for i in 50:
		s1.tick()
	check(st.save(s1.to_dict()), "deuxième sauvegarde")
	var back := World.new()
	back.from_dict(st.load_latest())
	check(back.month == s1.month and back.population() == s1.population(), "relecture fidèle (mois %d)" % back.month)
	check(norm(back.to_dict()) == norm(s1.to_dict()), "relecture identique octet pour octet")
	for i in 24:
		back.tick()
		s1.tick()
	check(norm(back.to_dict()) == norm(s1.to_dict()), "le monde relu continue la même histoire")
	# abîmer la plus récente
	var newest := ""
	var order := -1
	for i in 3:
		var p := "user://demeure_test_store/save_%d.json" % i
		if FileAccess.file_exists(p):
			var d = JSON.parse_string(FileAccess.get_file_as_string(p))
			if int(d["order"]) > order:
				order = int(d["order"])
				newest = p
	var fa := FileAccess.open(newest, FileAccess.WRITE)
	fa.store_string("{\"version\":1,\"order\":99,\"check\":\"x\",\"payload\":\"{}\"}")
	fa.close()
	var rec := st.load_latest()
	check(st.last_status == "repare", "la génération abîmée est détectée (%s)" % st.last_status)
	check(int(rec.get("month", -1)) == 50, "on repart de la génération saine précédente")
	check(FileAccess.file_exists(newest + ".abime"), "le fichier abîmé est mis de côté")
	var again := Store.new("user://demeure_test_store")
	again.load_latest()
	check(again.last_status == "ok", "au chargement suivant, tout est recousu")
	# tout abîmer
	for i in 3:
		var p := "user://demeure_test_store/save_%d.json" % i
		if FileAccess.file_exists(p):
			var g := FileAccess.open(p, FileAccess.WRITE)
			g.store_string("n'importe quoi")
			g.close()
	check(st.load_latest().is_empty() and st.last_status == "perdue", "aucune génération lisible : signalé, sans plantage")
	st.wipe()
	# vieille sauvegarde à laquelle il manque des champs
	var partial := World.new()
	partial.from_dict({"seed": 9, "name": "Vieux", "month": 30, "towns": [{"id": 3, "n": "Ancienne", "x": 1, "y": 1, "alive": true}]})
	Agents.ravaudeur(partial, true)
	check(invariants(partial) == "", "une sauvegarde incomplète est recousue")

	# --- boutures
	var src = planted_world(314)
	for i in 400:
		src.tick()
	var code: String = Bouture.make(src)
	check(code.begins_with("CQD1-") and code.length() < 2000, "bouture courte (%d caractères)" % code.length())
	var bd: Dictionary = Bouture.read(code)
	check(not bd.is_empty() and bd["w"] == "Essai", "bouture relue")
	check(Bouture.read(code.substr(0, code.length() - 9) + "AAAA" + code.right(5)).is_empty(), "bouture abîmée refusée")
	check(Bouture.read("bonjour").is_empty(), "texte quelconque refusé")
	var dst = planted_world(271)
	var before: int = dst.alive_cultures().size()
	check(dst.welcome(bd) == "", "bouture accueillie")
	check(dst.alive_cultures().size() == before + 1, "un nouveau peuple a accosté")
	check(dst.welcome(bd) != "", "la même bouture n'accoste qu'une fois")
	for i in 120:
		dst.tick()
	check(invariants(dst) == "", "le monde vit avec ses venus d'ailleurs")

	# --- horloge hors ligne
	var ck := Clock.new()
	ck.rhythm = "vif"
	check(ck.due(1000.0) == 0, "premier passage : rien à rattraper")
	check(ck.due(1000.0 + 900.0 * 3.5) == 3, "trois mois et demi d'absence → trois mois")
	check(absf(ck.residual - 450.0) < 0.01, "le demi-mois est gardé")
	check(ck.due(1000.0) == 0 and ck.clock_back, "horloge reculée : aucun voyage dans le temps")
	ck.set_rhythm("paisible")
	check(absf(ck.residual - 3600.0) < 0.01, "changer d'allure garde la fraction de mois")

	print("demeure_sim : %d vérifications, %d échecs" % [checks, failures])
	quit(0 if failures == 0 else 1)
