extends Node
## Assemble le jeu, l'interface et les menus ; règle la qualité et la cadence en continu.
var jeu: Jeu; var hud: Hud; var menu: Menu; var _ech := 1.0; var _lent := 0.0; var _tt := 0.0; var _ot := Vector3.ZERO; var _occ := false
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; randomize(); jeu = Jeu.new(); hud = Hud.new(); menu = Menu.new(); menu.app = self; menu.hud = hud; hud.menu = menu; hud.j = jeu; jeu.hud = hud; add_child(jeu); add_child(hud); add_child(menu); jeu.charge.connect(func(p): menu.charge = p); jeu.changer_carte.connect(_changer); appliquer(); Etat.change.connect(_leger); var a := OS.get_cmdline_user_args(); if a.is_empty() or not a[0].begins_with("essai"): titre()
func _leger() -> void: hud.placer()
func appliquer() -> void:
	Engine.max_fps = int(Etat.r.fps); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED); _ech = [0.62, 0.72, 0.85, 1.0, 1.0][int(Etat.r.qualite)]; get_viewport().scaling_3d_scale = _ech; get_viewport().msaa_3d = Viewport.MSAA_DISABLED if int(Etat.r.qualite) < 2 else (Viewport.MSAA_2X if int(Etat.r.qualite) < 4 else Viewport.MSAA_4X); get_viewport().positional_shadow_atlas_size = 1024
	if jeu.monde: jeu.monde.qualite(); jeu.fx.dens = [0.5, 0.7, 1.0, 1.2, 1.5][int(Etat.r.qualite)]
func _attente(oui: bool) -> void: menu.charge = 0.0 if oui else -1.0; menu._astuce = randi(); hud.cache_ = oui; if oui: hud._std = 0.0; hud._toasts.clear(); hud._msg = {}; hud.bandes(false); hud.boss(null); hud._cd = 0.0
func titre() -> void:
	if _occ: return
	_occ = true; get_tree().paused = false; jeu.pause = false; menu.page = ""; menu.pile.clear(); _attente(true); await get_tree().process_frame; await jeu.charger("monde", true); var t := jeu.thor; t.global_position = Vector3(6.0, 0, 838.0); t.global_position.y = jeu.monde.hp(t.global_position); t.lac = 0.35; t.etat = Thor.CINE; t.act = {"fige": true}; t.corps.jouer("idle_combat", 0.0); t.mj.saisir_(); t.vie = 100.0; t.forme_net(maxi(1, int(Etat.s.formes)) if Etat.s.fini else 1); t.corps.rotation.y = t.lac if false else t.corps.rotation.y; t.cape.replacer(); jeu.cam.film = true; Son.musique("mus_titre"); Son.ambiance("amb_pluie"); _tt = 0.0; await _finir(); menu.ouvrir("titre", true)
func _finir() -> void: # quelques images derrière le voile : les shaders se préparent
	for k in 6: await get_tree().process_frame
	menu.charge = 1.0; for k in 8: await get_tree().process_frame
	_attente(false); _occ = false
func _process(dt: float) -> void:
	_tt += dt; if jeu.titre and jeu.pret and jeu.thor: var p := jeu.thor.global_position; var a := 0.35 + 0.16 * sin(_tt * 0.07); jeu.cam.global_position = p + Vector3(sin(a) * 4.6, 1.0 + 0.12 * sin(_tt * 0.11), cos(a) * 4.6); var d := Vector3(cos(a), 0, -sin(a)); jeu.cam.look_at(p + Vector3.UP * 1.62 - d * 1.55, Vector3.UP); jeu.cam.fov = 40.0; if fmod(_tt, 7.0) < dt: Fx.i.eclair(jeu.thor.sol_sous(p + Vector3(randf_range(-60, 50), 0, -120)) + Vector3.UP * 220.0, jeu.thor.sol_sous(p + Vector3(randf_range(-60, 50), 0, -130)), Color(0.6, 0.8, 1.0), 2.4, 0.4, 5); jeu.monde.eclairer(Vector3(randf_range(-0.6, 0.6), 0.6, -0.7), Vector3(0.75, 0.88, 1.0), 1.4); Son.tonnerre(p + Vector3(0, 0, -300), 1.0)
	if not Etat.r.dyn or menu.page != "" or menu.charge >= 0.0 or not jeu.pret: return
	var but := float(Etat.r.fps); var f := hud.fps_; var bas: float = [0.45, 0.5, 0.58, 0.66, 0.75][int(Etat.r.qualite)]; var haut: float = [0.62, 0.72, 0.85, 1.0, 1.0][int(Etat.r.qualite)]; _lent = _lent + dt if f < but * 0.88 else (_lent - dt * 0.5 if f > but * 0.96 else move_toward(_lent, 0.0, dt)); if _lent > 0.8 and _ech > bas: _ech = maxf(bas, _ech - 0.06); get_viewport().scaling_3d_scale = _ech; _lent = 0.0
	elif _lent < -3.0 and _ech < haut: _ech = minf(haut, _ech + 0.04); get_viewport().scaling_3d_scale = _ech; _lent = 0.0
func nouvelle(n: int, d: int, libre: bool) -> void: Etat.nouvelle(n, d, libre); Etat._bc.clear(); _lancer()
func continuer(n: int) -> void: if Etat.charger(n): Etat._bc.clear(); _lancer()
func _lancer(pt := "") -> void:
	if _occ: return
	_occ = true; get_tree().paused = false; menu.page = ""; menu.pile.clear(); _attente(true); await get_tree().process_frame; await get_tree().process_frame; await jeu.charger(str(Etat.s.carte)); if pt != "" and jeu.pts.has(pt): jeu.thor.relever(Jeu._p(jeu.pts[pt]) + Vector3(1.8, 0, 1.8)); jeu.thor.global_position.y = jeu.monde.hp(jeu.thor.global_position); jeu.cam.placer()
	await _finir(); if Etat.s.etape == "reveil": jeu.film.intro()
	elif not Etat.fait("vu_" + jeu.monde.nom) and jeu.monde.nom != "monde": Etat.noter("vu_" + jeu.monde.nom); if Etat.s.chap > 0: hud.titre_chapitre(Etat.s.chap)
	if Etat.s.libre: hud.conseil("libre", "Tout est ouvert. Les autels voyagent entre les mondes, les grands ennemis attendent sur la boussole.")
func _changer(_carte: String, pt: String) -> void: hud.noir(0.0, 0.0); _lancer(pt)
