extends Node
## Captures du jeu en situation. args : liste de lettres
var m
func photo(n: String, k := 12) -> void:
	for i in mini(k, 14): await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/415583858575/scratchpad/j_%s.png" % n)
	print(n, " appels ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tri ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
func h(id: String) -> Habitant:
	for q in m.habitants: if q.id == id: return q
	return null
func mettre(id: String, piece: int, assis = null) -> Habitant:
	var q := h(id)
	q._ch.clear(); q._lacher(); q.h.pose = "auto"
	for p in q.maison.places:
		if p["piece"] == piece and (assis == null or p["assis"] == assis) and p["pris"] == null: q._se_poser(p); q._vaquer_ici(99); break
	return q
func pres(ma: Maison, x: float, y: float, z: float, vers: Vector3, t := -0.12) -> void:
	var g := ma.to_global(ma.V(x, y, z))
	var v := vers - g
	m.joueur.placer(g, atan2(-v.x, -v.z)); m.joueur.tangage = t; m.joueur.corps.voile = 0.0
	m.joueur._d = 2.75
func _ready():
	var q := " ".join(OS.get_cmdline_user_args().slice(1))
	Etat.dossier = "x"; Etat.nouvelle(); Etat.en_cours = false; Etat.reglages["qualite"] = 1
	var M = load("res://scripts/main.gd"); M.lancer = "aucun"
	m = load("res://main.tscn").instantiate(); m.robot = true
	add_child(m)
	while m.etat != "attente": await get_tree().process_frame
	m.commencer("nuit"); m.hud.fondu = 0.0; m.hud._mots.clear(); m._tuto = 1e9
	if "a" in q: await photo("a", 40)
	var b: Maison = m.village.maison("boulanger")
	if "b" in q:
		mettre("honore", 0, true); mettre("berthe", 0, true)
		pres(b, -0.4, 0, -1.8, b.to_global(b.V(-2.2, 0, 0.6)))
		await photo("b", 30)
	if "c" in q:
		var ga := h("adele"); ga._au_lit()
		var lm := ga.maison
		lm.pieces[3]["lampe"].allumer()
		pres(lm, lm.pu + 1.9, 3.0, 0.4, ga.global_position, -0.45)
		m.joueur.lacet -= 0.35; print("lampe ", lm.pieces[3]["lampe"].allume, " ", lm.pieces[3]["lampe"].lumiere.visible)
		await photo("c", 30)
		lm.pieces[3]["lampe"].eteindre(); await photo("c2", 30)
	if "s" in q:
		for id in ["adele", "odile", "honore"]:
			var x := h(id); x._au_lit()
			x.maison.pieces[x.lit["piece"]]["lampe"].allumer()
			var bx: Transform3D = x._lit_xf()
			m.fige = false
			for i in 9: await get_tree().process_frame
			m.fige = true; m.hud.visible = false; m.sans_coupe(); m.joueur.visible = false
			m.titre_cam.current = true
			var cote := 1.0 if x.maison.piece_de(bx * Vector3(1.6, 0.5, 0.3)) == x.lit["piece"] else -1.0
			m.titre_cam.global_position = bx * Vector3(1.5 * cote, 1.25, -0.2); m.titre_cam.look_at(bx * Vector3(0, 0.1, -0.95))
			await photo("s_" + id, 3)
	if "d" in q:
		var x := mettre("armand", 1); mettre("hortense", 1)
		var n := x.maison
		pres(n, 2.6, 0, -1.2, x.global_position)
		m.joueur.cible = null
		x.peur = 80; m.joueur.agir("apparition")
		await photo("d", 22)
		await photo("d2", 45)
	if "e" in q:
		m.temps = 60
		m.abbe.global_position = Vector3(-6, 0, Village.zr(-6) + 1.5); m.abbe._ch.clear(); m.abbe._attendre("veille", 99); m.abbe._cap = -PI / 2; m.abbe.rotation.y = -PI / 2
		m.joueur.placer(Vector3(-1.0, 0, Village.zr(-1) + 2.6), PI / 2); m.joueur.tangage = -0.05
		await photo("e", 25)
	if "f" in q:
		m.commencer("jour", 60.0); m.hud.fondu = 0.0
		mettre("honore", 0, true); mettre("berthe", 1)
		pres(b, -0.4, 0, -1.8, b.to_global(b.V(-2.2, 0, 0.6)))
		await photo("f", 30)
		m.joueur.placer(Vector3(4, 0, Village.zr(4) + 1.0), PI / 2); await photo("f2", 25)
	if "g" in q:
		Etat.effroi = 95; Etat.personne("honore")["raison"] = 40.0; Etat.personne("berthe")["brise"] = true; Etat.pouvoirs["courant"] = true
		m.ouvrir_livre(); await photo("g", 40)
		m.menus.reglages(m.menus.pause); await photo("g3", 40)
		m.menus.pause(); await photo("g2", 40)
	if "i" in q: m.reprendre_jeu(); m.au_titre_scene(); await photo("i", 40)
	get_tree().quit()
