extends Node3D
## Chef d'orchestre : bourg, habitants, nuit et jour, nœuds, rêves, films, fins.
const NUIT := 210.0
const JOUR := 150.0
var etat := "charge"          # charge, titre, film, jeu, reve, carte, fin
var fige := false
var village: Village
var joueur: Esprit
var habitants: Array[Habitant] = []
var abbe: Habitant
var hud: Hud
var menus: Menus
var reve: Node = null
var film: Node = null
var noeud_visible: Node3D = null
var rose_puits: Node3D = null
var but_maison: Maison = null
var titre_cam: Camera3D
var robot := false            # les tests sautent les attentes d'image
var phase: String:
	get: return Etat.phase
var temps: float:
	get: return Etat.temps
	set(v): Etat.temps = v
var _t := 0.0
var _hasard := 8.0
var _sauve := 20.0
var _change := false
var _maison_noeud: Maison
var _coeur := 0.0
var _tuto := 0.0
var _mesure := Vector2(-4.0, 0.0)     # secondes écoulées, images comptées
static var lancer := ""       # après rechargement de la scène

func duree() -> float: return NUIT if phase == "nuit" else JOUR

func _ready() -> void:
	var c := CanvasLayer.new(); c.layer = 5; add_child(c)
	hud = Hud.new(); hud.monde = self; hud.fondu = 1.0; hud.fondu_but = 1.0; c.add_child(hud)
	var c2 := CanvasLayer.new(); c2.layer = 10; add_child(c2)
	menus = Menus.new(); menus.monde = self; c2.add_child(menus)
	var att := Label.new()
	att.text = "Sombreval s'endort"
	att.add_theme_font_override("font", Menus.ITALIQUE); att.add_theme_font_size_override("font_size", 34); att.add_theme_color_override("font_color", Color(Menus.OS_, 0.8))
	att.set_anchors_preset(Control.PRESET_CENTER); att.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c2.add_child(att)
	RenderingServer.global_shader_parameter_set("wind", 0.35)
	village = Village.new()
	add_child(village)
	await village.construire(func(): await get_tree().process_frame)
	for m in village.maisons:
		var k := 0
		for g in m.d["gens"]:
			var h := Habitant.new()
			add_child(h)
			h.naitre(m, g, k, self)
			m.habitants.append(h); habitants.append(h)
			if h.abbe(): abbe = h
			k += 1
	joueur = Esprit.new()
	joueur.monde = self
	add_child(joueur)
	joueur.placer(Vector3(30, 0, 0))
	Habitant.Human.focus = joueur
	titre_cam = Camera3D.new(); titre_cam.fov = 58; titre_cam.near = 0.1; titre_cam.far = 200; add_child(titre_cam)
	qualite()
	att.queue_free()
	get_tree().set_auto_accept_quit(false)
	get_tree().quit_on_go_back = false
	if lancer == "nouvelle": lancer = ""; _partir()
	elif lancer == "aucun": lancer = ""; etat = "attente"
	else: au_titre_scene()

func qualite() -> void:
	village.regler_qualite(int(Etat.reglages["qualite"]))

func _notification(n: int) -> void:
	if n == NOTIFICATION_WM_GO_BACK_REQUEST or n == NOTIFICATION_APPLICATION_PAUSED or n == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("mobile"):
		if etat in ["jeu", "reve"] and not fige: ouvrir_pause()
		elif n == NOTIFICATION_WM_GO_BACK_REQUEST:
			if menus.page in ["pause", "livre"]: reprendre_jeu()
			elif menus.page in ["reglages", "credits", "sur"]: (menus.titre if etat == "titre" else menus.pause).call()
			elif menus.page == "titre": get_tree().quit()
	elif n == NOTIFICATION_WM_CLOSE_REQUEST:
		Etat.sauver(); get_tree().quit()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"): _notification(NOTIFICATION_WM_GO_BACK_REQUEST)

# ------------------------------------------------------------ titre, départ

func au_titre_scene() -> void:
	etat = "titre"; fige = false
	hud.actif = false
	joueur.visible = false; joueur.corps.fumee.emitting = false
	sans_coupe()
	village.lumiere(0.0, 0.0)
	Etat.phase = "nuit"; Etat.temps = 20.0
	_lampes("nuit")
	for h in habitants: h.commencer("nuit")
	titre_cam.current = true
	Son.ambiance({"m_nuit": 0.8, "night": 0.5, "wind": 0.35})
	hud.fondu_but = 0.0
	menus.titre()

func sans_coupe() -> void:
	RenderingServer.global_shader_parameter_set("spectre", Vector4(0, -99, 0, 0))
	RenderingServer.global_shader_parameter_set("tranche_d", Vector4(1, 1, 1, 0))

func nouvelle() -> void:
	menus.fermer()
	hud.fondu_but = 1.0
	lancer = "nouvelle"
	await get_tree().create_timer(0.9).timeout
	get_tree().reload_current_scene()

func _partir() -> void:
	Etat.nouvelle()
	etat = "film"
	film = preload("res://scripts/film.gd").new()
	film.monde = self
	add_child(film)
	await film.prologue()
	film.queue_free(); film = null
	Habitant.Human.focus = joueur
	commencer("nuit")

func reprendre() -> void:
	if not Etat.charger(): nouvelle(); return
	menus.fermer()
	hud.fondu_but = 1.0
	await get_tree().create_timer(0.0 if robot else 0.8).timeout
	for h in habitants: h.fiche = Etat.personne(h.id)
	for m in village.maisons:
		for o in m.objets:
			if o.aime != "" and Etat.personne(o.aime)["aime"]: o.casser_deja()
	commencer(Etat.phase, Etat.temps)

func au_titre() -> void:
	Etat.sauver()
	get_tree().paused = false
	hud.fondu_but = 1.0
	menus.fermer()
	await get_tree().create_timer(0.8).timeout
	get_tree().reload_current_scene()

# ------------------------------------------------------------ jour et nuit

func _lampes(ph: String) -> void:
	for m in village.maisons:
		for i in 4:
			var p := m.pieces[i]
			if p["lampe"]:
				if ph == "nuit" and not m.d["gens"].is_empty(): p["lampe"].allumer()
				else: p["lampe"].eteindre_vite()
			if p["feu"]:
				if m.d["gens"].is_empty(): p["feu"].eteindre_vite()
				else: p["feu"].allumer()
		m.vitres()
	for r in village.reverberes:
		if ph == "nuit": r.allumer()
		else: r.eteindre_vite()

func commencer(ph: String, t := 0.0) -> void:
	Etat.phase = ph; Etat.temps = t
	fige = false; etat = "jeu"; _change = false
	for m in village.maisons: m.ranger()
	_lampes(ph)
	for h in habitants:
		h.fiche = Etat.personne(h.id)      # une nouvelle partie remplace toutes les fiches
		h.commencer(ph)
	joueur.visible = true
	joueur.cam.current = true
	joueur.essence = joueur.maxi_()
	joueur.disperse = 0.0; joueur.corps.voile = 1.0
	var r := village.repaire
	joueur.placer(r.to_global(Vector3(r.X(-1.5), 0, 1.6)), r.rotation.y + PI)
	_lumiere()
	hud.lacher_tout()
	hud.actif = true
	hud.fondu_but = 0.0
	hud.mot(("Nuit %d" if ph == "nuit" else "Jour %d") % Etat.jour, _sous_titre())
	Son.joue("crepuscule" if ph == "nuit" else "aube", null, -2.0)
	if ph == "jour": Son.joue("crow", null, -8.0)
	_verifier_noeuds()
	Etat.sauver()

func _sous_titre() -> String:
	if Etat.noeuds.size() >= 7: return "Quelqu'un t'attend au puits"
	if phase == "jour": return "Reste à l'abri du soleil. Dedans, tout t'appartient."
	return ["Ils dorment. Va leur rappeler ton nom.", "Le vent est avec toi.", "Ils ont mis des verrous. C'est touchant.", "Personne n'éteint plus sa lampe."][(Etat.jour - 1) % 4]

func _basculer() -> void:
	if _change: return
	_change = true
	fige = true
	hud.lacher_tout(); hud.actif = false
	hud.fondu_but = 1.0
	await get_tree().create_timer(0.05 if robot else 1.3).timeout
	if phase == "nuit": commencer("jour")
	else: Etat.jour += 1; commencer("nuit")

func attendre() -> void:
	reprendre_jeu(); _basculer()

func _lumiere() -> void:
	var d := duree()
	var bord := 14.0
	var c := maxf(smoothstep(bord, 0.0, temps), smoothstep(d - bord, d, temps))
	if phase == "nuit":
		village.lumiere(c * 0.10, c * 0.8)
		if joueur.maison: village.env.ambient_light_energy *= 1.3
	else: village.lumiere(1.0 - c * 0.35, c * 0.9)

# ------------------------------------------------------------ boucle

func _process(dt: float) -> void:
	_t += dt
	if etat == "titre":
		var a := _t * 0.035
		titre_cam.global_position = Vector3(-6 + 20 * sin(a), 3.4 + 0.8 * sin(a * 1.7), 3.2 + 1.2 * cos(a))
		titre_cam.look_at(titre_cam.global_position + Vector3(-1.0, 0.02 + 0.05 * sin(a * 2.0), -0.22 + 0.3 * sin(a * 0.8)))
		return
	if etat != "jeu" or fige: return
	Etat.stats["temps"] += dt
	if rose_puits == null: temps += dt
	if fmod(_t, 0.25) < dt: _lumiere()
	if temps >= duree(): _basculer(); return
	_ambiance(dt)
	_conseils(dt)
	_fluidite(dt)
	_sauve -= dt
	if _sauve < 0: _sauve = 20.0; Etat.sauver()

func _fluidite(dt: float) -> void:
	## Tant que la joueuse ou le joueur n'a pas choisi, la qualité descend d'elle-même si le téléphone peine.
	if not Etat.reglages["auto"] or not OS.has_feature("mobile"): return
	_mesure.x += dt
	if _mesure.x > 0.0: _mesure.y += 1.0
	if _mesure.x < 8.0: return
	var ips := _mesure.y / _mesure.x
	_mesure = Vector2(-3.0, 0.0)
	if ips >= 27.0: return
	if Etat.reglages["qualite"] > 0: Etat.regler("qualite", int(Etat.reglages["qualite"]) - 1); qualite()
	elif get_viewport().scaling_3d_scale > 0.5: get_viewport().scaling_3d_scale = 0.5

func _ambiance(dt: float) -> void:
	var p := 0.0
	for h in habitants:
		if h.ici == joueur.maison and h.eveille(): p = maxf(p, h.peur / 100.0)
	var menace := abbe.porte_flamme() and abbe.global_position.distance_to(joueur.global_position) < 14.0
	if menace: p = maxf(p, 0.75)
	village.angoisse = lerpf(village.angoisse, p * 0.6, dt)
	var b := {}
	if phase == "nuit": b = {"m_nuit": 0.75 * (1.0 - 0.6 * p), "night": 0.55 if joueur.maison == null else 0.18, "wind": 0.45 if joueur.maison == null else 0.15, "m_peur": smoothstep(0.35, 0.9, p)}
	else: b = {"m_jour": 0.8 * (1.0 - 0.5 * p), "wind": 0.25 if joueur.maison == null else 0.06, "m_peur": smoothstep(0.45, 1.0, p) * 0.7}
	Son.ambiance(b)
	_coeur -= dt
	if p > 0.5 and _coeur < 0.0 and joueur.maison: _coeur = lerpf(1.3, 0.55, p); Son.joue("heart", null, -9.0 + 6.0 * p)
	_hasard -= dt
	if _hasard < 0.0:
		_hasard = randf_range(9, 22)
		var o := joueur.global_position + Vector3(randf_range(-1, 1), 0.2, randf_range(-1, 1)).normalized() * 22.0
		Son.joue((["owl", "dog", "wolf", "branch", "owl", "gale_"] if phase == "nuit" else ["crow", "dog", "crow", "bell"]).pick_random(), o, -4.0)

func bruit(pos: Vector3, portee: float, peur: float, sorte: String, m: Maison, p: int) -> void:
	if Etat.a("courant") and sorte == "pas": return
	for h in habitants:
		var a := h.peur
		h.entendre(pos, portee, peur, sorte, m, p)
		compter(h, h.peur - a)

func compter(h: Habitant, r: float) -> void:
	## La peur fait un peu d'effroi, même sans cri.
	if r > 7.0 and h.peur < 100.0: gain(int(r / 7.0), "%s a peur" % (h.d["nom"] as String).split(" ")[0 if not h.abbe() else 1])

func gain(n: int, pourquoi: String) -> void:
	Etat.gagner(n)
	hud.gain(n, pourquoi)

func sur_cri(h: Habitant) -> void:
	Etat.stats["cris"] += 1
	gain(12, "%s hurle" % h.d["nom"])
	joueur.gagner(28.0 if Etat.a("faim") else 9.0)
	Etat.vibrer(90)
	joueur.secousse = maxf(joueur.secousse, 0.4)
	abbe.alerter(h.ici if h.ici else h.maison)
	for q in habitants:
		if q != h: q.entendre(h.global_position, 13.0, 17.0, "hurlement", h.ici, h.piece)

func sur_aime(id: String, _o: Objet) -> void:
	var f := Etat.personne(id)
	f["aime"] = true
	var g := Donnees.personne(id)
	for h in habitants:
		if h.id == id:
			gain(15, "%s, perdu" % g["aime_nom"])
			if h.eveille() and h.ici == _o.maison: h.dire("aime"); h.peur = minf(95.0, h.peur + 20.0)
			h.perdre(40.0 if h.d.get("rose", false) else 24.0)

func sur_brise(h: Habitant) -> void:
	gain(30, "%s a cédé" % h.d["nom"])
	Son.joue("brisee", null, 0.0)
	Etat.vibrer(260)
	hud.mot(h.d["nom"], h.d["brise"])
	_verifier_noeuds()
	Etat.sauver()

func _verifier_noeuds() -> void:
	if noeud_visible == null:
		for m in village.maisons:
			if m.d["gens"].is_empty() or m.d["id"] in Etat.noeuds: continue
			if m.d["gens"].all(func(g): return Etat.personne(g["id"])["brise"]):
				_maison_noeud = m
				noeud_visible = Node3D.new()
				m.add_child(noeud_visible)
				noeud_visible.position = Vector3(m.X(m.px - 1.3), 1.35, 1.9)
				_modele_noeud(noeud_visible)
				hud.mot("Le nœud se desserre", "%s. Cherche la lueur rouge." % m.d["nom"])
				break
	if Etat.noeuds.size() >= 7 and rose_puits == null: _appeler_rose()
	but_maison = village.repaire if false else null

func _modele_noeud(n: Node3D) -> void:
	# Une mèche de cheveux nouée sur un anneau de fer.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for brin in 26:
		var a0 := brin * 0.61
		var prec := []
		for i in 25:
			var t := TAU * i / 24.0
			var r := 0.13 + 0.018 * sin(t * 3.0 + a0) + 0.008 * sin(brin * 7.0)
			var p := Vector3(cos(t) * r, sin(t) * r * 1.15 - maxf(0, -sin(t)) * 0.05 * (brin % 5), 0.02 * sin(t * 2.0 + a0 * 2.0) + 0.012 * cos(a0))
			var e := Vector3(cos(t), sin(t), 0.6).normalized() * 0.0035
			if i > 0:
				for q in [prec[0], prec[1], p + e, p + e, prec[1], p - e]: st.add_vertex(q)
			prec = [p + e, p - e]
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new(); m.albedo_color = Color("1a0e08"); m.emission_enabled = true; m.emission = Color("7a1408"); m.emission_energy_multiplier = 1.4; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = 0.5
	mi.material_override = m
	mi.layers = 31
	n.add_child(mi)
	Fx.halo(n, Vector3.ZERO, 1.3, Color(0.9, 0.15, 0.06, 0.55), true)
	var l := OmniLight3D.new(); l.light_color = Color("ff3a1c"); l.light_energy = 1.6; l.omni_range = 4.0; l.light_cull_mask = 2; n.add_child(l)
	var tw := n.create_tween().set_loops()
	tw.tween_property(mi, "rotation:y", TAU, 6.0).from(0.0)

func denouer() -> void:
	if noeud_visible == null or etat != "jeu" or fige: return
	var m := _maison_noeud
	Etat.noeuds.append(m.d["id"])
	Son.joue("noeud", null, 2.0)
	Etat.vibrer(300)
	noeud_visible.queue_free(); noeud_visible = null
	joueur.cible = null
	etat = "carte"; fige = true
	hud.actif = false; hud.lacher_tout()
	Etat.gagner(40)
	Etat.sauver()
	Son.ambiance({"m_film": 0.5, "wind": 0.3})
	await menus.carte("Nœud %d sur 7" % Etat.noeuds.size(), m.d["souvenir"])
	etat = "jeu"; fige = false; hud.actif = true
	joueur.essence = joueur.maxi_()
	_verifier_noeuds()

# ------------------------------------------------------------ dispersion

func revenir() -> void:
	var r := village.repaire
	hud.fondu = 1.0; hud.fondu_but = 0.0
	joueur.essence = joueur.maxi_() * 0.6
	joueur.corps.voile = 1.0
	joueur.placer(r.to_global(Vector3(r.X(-1.5), 0, 1.6)), r.rotation.y + PI)
	hud.mot("Dispersée", "Tu te rassembles dans la maison d'Élie.")

# ------------------------------------------------------------ rêves

func entrer_reve(h: Habitant) -> bool:
	if etat != "jeu" or fige or not h.dort(): return false
	if h.d.get("rose", false) and Etat.noeuds.size() < 6:
		hud.mot("Pas elle", "Défais d'abord les six autres nœuds."); joueur.recharge["hanter"] = 2.0; return false
	if h.reve_fait: hud.mot("Son sommeil est vide", "Reviens une autre nuit."); joueur.recharge["hanter"] = 2.0; return false
	etat = "reve"; fige = true
	hud.lacher_tout(); hud.actif = false
	Son.joue("reve_entre", null, 2.0)
	hud.fondu_but = 1.0
	h.reve_fait = true
	await get_tree().create_timer(0.05 if robot else 1.0).timeout
	reve = preload("res://scripts/reve.gd").new()
	reve.monde = self; reve.dormeur = h
	village.visible = false; joueur.visible = false
	village.process_mode = Node.PROCESS_MODE_DISABLED
	for q in habitants: q.visible = false
	add_child(reve)
	hud.reve = reve
	hud.actif = true; hud.fondu_but = 0.0
	fige = false
	return true

func quitter_reve() -> void: reprendre_jeu(); if reve: reve.finir(false)

func sortir_reve(gagne: bool, prises: int) -> void:
	hud.lacher_tout(); hud.actif = false; hud.fondu_but = 1.0
	await get_tree().create_timer(0.05 if robot else 0.9).timeout
	var h: Habitant = reve.dormeur
	hud.reve = null
	reve.queue_free(); reve = null
	village.visible = true; joueur.visible = true
	village.process_mode = Node.PROCESS_MODE_INHERIT
	village.retablir()
	for q in habitants: q.visible = not q.parti
	joueur.cam.current = true
	_lumiere()
	etat = "jeu"; fige = false
	hud.actif = true; hud.fondu_but = 0.0
	joueur._scan = 0.2; joueur.cible = null
	if gagne:
		Etat.stats["reves"] += 1
		Etat.personne(h.id)["reves"] += 1
		gain(25, "son rêve est mort")
		h.reveiller(joueur.global_position, h.maison, h.piece, true)
		h.perdre(60.0 if h.d.get("rose", false) else 28.0)
	else:
		joueur.essence = maxf(12.0, joueur.essence - 35.0)
		if prises > 0: h.perdre(prises * 4.0)
		hud.mot("Repoussée", "La Veilleuse garde ce rêve. Une autre nuit, peut-être.")
	Etat.sauver()

# ------------------------------------------------------------ fin

func _appeler_rose() -> void:
	var h := Habitant.Human.new()
	h.body = "heritiere"; h.variant = 1
	rose_puits = Node3D.new()
	add_child(rose_puits)
	rose_puits.add_child(h)
	h.material.set_shader_parameter("tint", Color.WHITE)
	h.hold(Habitant.Human.prop("lantern"), "lantern")
	rose_puits.position = Vector3(-2.0, -0.1, Village.zr(-2) + 2.0)
	rose_puits.rotation.y = -PI / 2 - 0.5
	var l := OmniLight3D.new(); l.light_color = Color("ffce8a"); l.light_energy = 2.2; l.omni_range = 8.0; l.position = Vector3(0.4, 1.3, -0.4); rose_puits.add_child(l)
	for q in habitants:
		if q.id == "rose": q.partir_tout_de_suite()
	hud.mot("Le septième nœud est défait", "Rose t'attend au puits.")

func parler_rose() -> void:
	if etat != "jeu" or fige: return
	etat = "carte"; fige = true; hud.actif = false; hud.lacher_tout()
	Son.ambiance({"m_film": 0.7, "wind": 0.35})
	await menus.carte("Rose", "« Je savais que c'était toi. Tous les soirs, j'attendais que tu viennes, et tu ne venais jamais jusqu'à moi. »", 0.72)
	await menus.carte("Rose", "« Ils avaient promis de garder ton nom. Ils l'ont gratté dans le registre de la chapelle. Moi, je l'ai écrit partout. Élie. Élie Garance. »", 0.72)
	await menus.carte("Rose", "« Les nœuds sont défaits. La nuit est à toi, maintenant. Rien ne te retient plus. Qu'est-ce que tu vas en faire ? »", 0.72)
	menus.choix("La nuit entière tient dans ta main.", [["rendre", "Rendre la nuit", "Reprendre leurs cauchemars, tous, et t'en aller avec."], ["regner", "Régner", "Garder la nuit. Ne plus jamais être celui qu'on oublie."]], finir)

func finir(c: String) -> void:
	etat = "fin"; fige = true
	Etat.fin = c
	if not c in Etat.fins: Etat.fins.append(c)
	Etat.sauver()
	film = preload("res://scripts/film.gd").new()
	film.monde = self
	add_child(film)
	await film.fin(c)
	hud.fondu = 1.0; hud.fondu_but = 1.0
	get_tree().reload_current_scene()

# ------------------------------------------------------------ boutons

func bouton(k: String) -> void:
	if fige: return
	if reve:
		if k == "pause": ouvrir_pause()
		elif k == "hanter": reve.agir()
		return
	match k:
		"pause": ouvrir_pause()
		"livre": ouvrir_livre()
		"haut", "bas": pass
		_: joueur.agir(k)

func tourner(d: Vector2) -> void:
	if reve: reve.regarder(d)
	else: joueur.regarder(d)

func ouvrir_pause() -> void:
	fige = true; hud.lacher_tout(); hud.actif = false
	get_tree().paused = true
	Etat.sauver()
	menus.pause()

func ouvrir_livre() -> void:
	fige = true; hud.lacher_tout(); hud.actif = false
	get_tree().paused = true
	Son.joue("passe_mur", null, -8.0, 1.6)
	menus.livre()

func reprendre_jeu() -> void:
	menus.fermer()
	get_tree().paused = false
	fige = false
	hud.actif = true

# ------------------------------------------------------------ conseils des premières minutes

func _conseils(dt: float) -> void:
	_tuto -= dt
	if _tuto > 0.0: return
	_tuto = 0.3
	var v: Dictionary = Etat.vu
	var j := joueur
	var c := ""
	if not v.has("bouge"):
		c = "Pose ton pouce à gauche pour glisser.\nÀ droite, regarde autour de toi."
		if j.v.length() > 1.5: v["bouge"] = true
	elif not v.has("mur"):
		c = "Les murs ne te retiennent plus.\nTraverse la rue, entre dans une maison éclairée."
		if j.maison and j.maison != village.repaire: v["mur"] = true
	elif not v.has("objet"):
		c = "Approche-toi d'un objet qui luit et touche la main.\nIls viendront voir. Laisse-les venir."
		if Etat.stats["objets"] > 0: v["objet"] = true
	elif not v.has("noir"):
		c = "Souffle leur lampe : dans le noir, seuls,\nils ont deux fois plus peur."
		if (j.maison and not j.maison.eclairee(j.piece) and j.maison != village.repaire) or v.get("noir_t", 0) > 60: v["noir"] = true
		v["noir_t"] = v.get("noir_t", 0) + 1
	elif not v.has("apparition"):
		c = "Quand quelqu'un tremble déjà, apparais.\nS'il hurle, sa raison s'use."
		if Etat.stats["apparitions"] > 0: v["apparition"] = true
	elif not v.has("reve"):
		var prox := false
		for h in habitants: if h.dort() and h.ici == j.maison and j.maison != null: prox = true
		if prox: c = "Quelqu'un dort à l'étage. Monte avec la flèche,\npenche-toi sur lui et entre dans son rêve."
		if Etat.stats["reves"] > 0: v["reve"] = true
	elif not v.has("livre"):
		if Etat.effroi >= 50: c = "Tu as de l'effroi à dépenser.\nOuvre le livre, en haut à droite."
		if not Etat.pouvoirs.is_empty(): v["livre"] = true
	if abbe.porte_flamme() and abbe.global_position.distance_to(j.global_position) < 11.0 and v.get("abbe", 0) < 40:
		c = "La lanterne de l'abbé te brûle.\nFuis dans un mur, ou souffle sa flamme."
		v["abbe"] = v.get("abbe", 0) + 1
	if phase == "jour" and j.maison == null and v.get("soleil", 0) < 30:
		c = "Le jour te brûle dehors.\nPasse vite d'une maison à l'autre."
		v["soleil"] = v.get("soleil", 0) + 1
	hud.conseil(c)
