extends Node
## Un robot joue la partie entière : film, nuits, jours, rêves, nœuds, fin choisie, retour au titre.
## Il passe par les mêmes commandes que le joueur (manette, regard, boutons) et paie les mêmes prix.
## Arguments : fin (rendre / regner) [vitesse] [reprise]. « reprise » coupe au milieu et recharge la sauvegarde.
var fin := "rendre"
var M: Node
var but_h: Habitant
var _der := ""
var secondes := 0.0
var journal := {}
var _coince := 0.0
var _dp := Vector3.ZERO
var reprise := false
var film_vu := 0
var _attend := 0.0
var _info := 0.0
var _raz := 0
var _vises := {}
func note(t: String) -> void: print("[%5.1f min, %s %d] %s" % [secondes / 60.0, Etat.phase, Etat.jour, t])

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	fin = a[1]; Engine.time_scale = float(a[2]) if a.size() > 2 else 10.0
	reprise = a.size() > 3
	Engine.max_fps = 0
	seed(int(a[4]) if a.size() > 4 else 7)
	for f in ["malnuit.json", "malnuit.json.bak"]: DirAccess.remove_absolute(OS.get_user_data_dir() + "/" + f)
	get_tree().change_scene_to_file.call_deferred("res://main.tscn")
	process_priority = -10

func _process(dt: float) -> void:
	M = get_tree().current_scene
	if M == null or not M is Node3D or not "etat" in M or M.menus == null: return
	_attend -= dt
	if M.etat != _der: note("état " + M.etat); _der = M.etat
	match M.etat:
		"titre":
			if _attend > 0: return
			_attend = 6.0
			if Etat.fin != "":
				M.menus._credits(); note("RETOUR AU TITRE, fin « %s », sauvegarde reprenable : %s" % [Etat.fin, Etat.existe()])
				print("BILAN ", Etat.stats, " jour ", Etat.jour, " pouvoirs ", Etat.pouvoirs.size(), " essence perdue ", journal)
				get_tree().quit(); set_process(false)
			elif Etat.existe(): note("on continue la partie"); M.reprendre()
			else: M.nouvelle()
		"film", "fin":
			if M.menus.page == "carte": _carte()
			else: film_vu += 1
		"carte": _carte()
		"jeu": secondes += dt; _jeu(dt)
		"reve": secondes += dt; _reve(dt)
	if Etat.noeuds.size() != _raz: _raz = Etat.noeuds.size(); note("NŒUDS %d" % _raz)

func _carte() -> void:
	if _attend > 0: return
	_attend = 1.0
	if M.menus.page == "carte": M.menus._avance.call()
	elif M.menus.page == "choix":
		note("choix : " + fin)
		M.menus.fermer(); M.finir(fin)

func aller(p: Vector3, pres := 0.5) -> bool:
	var j: Esprit = M.joueur
	var q := p - j.global_position
	var y := q.y; q.y = 0
	M.hud.presse.erase("haut"); M.hud.presse.erase("bas")
	if absf(y) > 0.35: M.hud.presse["haut" if y > 0 else "bas"] = true
	if q.length() < pres: M.hud.pouce = Vector2.ZERO; return absf(y) < 0.6
	j.lacet = lerp_angle(j.lacet, atan2(-q.x, -q.z), 0.4)
	M.hud.pouce = Vector2(0, -1) * clampf(q.length(), 0.4, 1.0)
	return false

func _jeu(dt: float) -> void:
	M.hud.pouce = Vector2.ZERO
	_info -= dt
	if _info < 0:
		_info = 180.0
		var r := 0.0
		for h in M.habitants: r += h.fiche["raison"]
		note("raison totale %d, essence %d, effroi %d, cible %s (%s, peur %d, à %.1f m), réel %d s, %d img/s" % [r, M.joueur.essence, Etat.effroi, but_h.id if but_h else "-", but_h.etat if but_h else "", but_h.peur if but_h else 0.0, but_h.global_position.distance_to(M.joueur.global_position) if but_h else 0.0, Time.get_ticks_msec() / 1000, Engine.get_frames_per_second()])
	if M.fige: return
	var j: Esprit = M.joueur
	if j.disperse > 0: journal["disperse"] = journal.get("disperse", 0) + dt; return
	if reprise and Etat.noeuds.size() == 2:
		reprise = false
		var av := [Etat.jour, Etat.phase, Etat.effroi, Etat.noeuds.duplicate(), Etat.pouvoirs.size(), Etat.pouvoirs.has("main"), Etat.personne("honore")["raison"]]
		note("coupure volontaire"); Etat.sauver(); Etat.nouvelle(); Etat.en_cours = false
		Etat.charger()
		var ap := [Etat.jour, Etat.phase, Etat.effroi, Etat.noeuds.duplicate(), Etat.pouvoirs.size(), Etat.pouvoirs.has("main"), Etat.personne("honore")["raison"]]
		note("sauvegarde %s" % ("IDENTIQUE" if str(av) == str(ap) else "ECHEC %s %s" % [av, ap]))
		M.etat = "x"; get_tree().reload_current_scene(); return
	for u in Donnees.AMELIORATIONS:
		if not Etat.a(u["id"]) and Etat.effroi >= u["prix"]: Etat.acheter(u["id"]); note("pouvoir : " + u["nom"]); break
	if M.rose_puits: 
		if aller(M.rose_puits.global_position + Vector3(0, 0, 1.2), 1.0) or j.cible == M.rose_puits: j.agir("hanter")
		return
	if M.noeud_visible:
		if aller(M.noeud_visible.global_position - Vector3.UP * 1.3, 1.2) or j.cible == M.noeud_visible: j.agir("hanter")
		return
	if j.brule > 0.3 and M.abbe.porte_flamme() and j.cible == M.abbe: j.agir("hanter"); return
	if j.essence < 14.0: _attend = 5.0 if _attend <= 0 else _attend
	# choisir quelqu'un
	if but_h == null or but_h.brise() or but_h.parti or randf() < dt * 0.02 or (but_h.dort() and but_h.reve_fait):
		but_h = null
		var n := 1e9
		for h in M.habitants:
			if h.parti or h.brise() or (h.dort() and h.reve_fait) or h.maison.d["id"] in Etat.noeuds: continue
			if h.id == "rose" and Etat.noeuds.size() < 6: continue
			if h.ici == null and M.phase == "jour": continue
			var w: float = h.fiche["raison"] + h.global_position.distance_to(j.global_position) * 0.8 + (60.0 if h.abbe() else 0.0) - h.peur * 0.3
			for v in h.maison.habitants: if v.brise(): w -= 40
			if w < n: n = w; but_h = h
	if but_h == null:
		journal["attente"] = journal.get("attente", 0) + dt
		aller(M.village.repaire.global_position, 1.0)
		return
	var h := but_h
	if h.dort():
		aller(h.buste() - Vector3.UP * 0.3 + h.global_basis.x * 0.6, 0.7)
		if j.cible == h: j.agir("hanter")
		return
	if h.id == "rose":
		# Elle ne craint rien : on casse la pendule d'Élie puis on attend son sommeil.
		if not Etat.personne("rose")["aime"]:
			for o in h.maison.objets:
				if o.aime == "rose":
					aller(o.point() - Vector3.UP * 0.9, 0.9)
					if j.cible == o: j.agir("hanter")
					return
		var l := h.maison.to_global(h.maison.noeuds[h.lit["noeud"]])
		aller(l, 0.6)
		return
	# briser l'objet aimé quand la personne est là
	var aime: Objet = null
	for o in h.maison.objets: if o.aime == h.id and o.dispo(): aime = o
	if aime and j.essence > 20.0 and h.peur > 25.0:
		aller(aime.point() - Vector3.UP * 0.9, 0.9)
		if j.cible == aime: j.agir("hanter")
		return
	var pres := j.maison == h.ici and j.piece == h.piece and h.global_position.distance_to(j.global_position) < 4.0
	aller(h.global_position + Vector3(0, 0, 0), 2.0)
	if not pres: return
	var seuil := 38.0 if Etat.a("visage") else 62.0
	if h.peur > seuil and j.peut("apparition"): j.agir("apparition"); return
	if Etat.a("discorde") and not h.dispute_faite and j.peut("murmure") and randf() < 0.02: j.agir("murmure"); return
	if Etat.a("fracas") and j.peut("fracas") and h.peur > 20 and h.peur < 60: j.agir("fracas"); return
	if j.essence > 36.0 and j.cible is Objet and randf() < dt * 0.9: j.agir("hanter")

func _reve(dt: float) -> void:
	var r = M.reve
	if r == null or M.fige or r._fini: return
	var p: Vector3 = r.joueur.global_position
	if r._final >= 0: return
	if r.verbe() != "": r.agir(); return
	var but: Vector3 = r.reveur.global_position
	var n := 1e9
	for l in r.lueurs:
		var w: float = l.global_position.distance_to(p) + maxf(0, 9.0 - l.global_position.distance_to(r.veilleuse.global_position)) * 3.0
		if w < n: n = w; but = l.global_position
	var d := but - p; d.y = 0; d = d.normalized()
	var o: Vector3 = p - r.veilleuse.global_position; o.y = 0
	if o.length() < 7.5: d = (d + o.normalized() * (7.5 - o.length()) * 0.6 + o.normalized().cross(Vector3.UP) * 0.5).normalized()
	r.lacet = atan2(-d.x, -d.z); M.hud.pouce = Vector2(0, -1)
