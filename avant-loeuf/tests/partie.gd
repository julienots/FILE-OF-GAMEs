extends Node
## partie [etape de départ] [étape de fin] [vitesse] : un robot joue le jeu entier par les mêmes commandes que le joueur.
var main: Node
var jeu: Node3D
var t0 := 0
var _e := -1
var _ec := 0.0
var _k := 0.0
var fin := 17
var ok := true
var _dern := Vector3.ZERO
var _immo := 0.0
var _oeuf := 0.0
var _im: Array = []
var _iv := 0.0
var _ip := 0.0
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var dep := int(a[1]) if a.size() > 1 else 0; fin = int(a[2]) if a.size() > 2 else 33; var v := float(a[3]) if a.size() > 3 else 6.0
	load("res://scripts/main.gd").rapide = true; main = load("res://main.tscn").instantiate(); add_child(main)
	while main.jeu == null or not main.jeu.pret or main.etat != "titre": await get_tree().process_frame
	print("titre atteint en %.1f s" % (Time.get_ticks_msec() / 1000.0)); jeu = main.jeu; jeu.robot = true; jeu.fin_atteinte.connect(func(): print("  générique atteint"); await get_tree().create_timer(6.0).timeout; var l := Etat.lu(); print("après le générique : ", main.etat, " / ", main.menus.page, ", sur le disque : atteint ", l.get("atteint"), ", fini ", l.get("fini")); _bilan(true)); Etat.nouvelle(); Etat.partie["etape"] = dep; if dep > 0: Etat.partie["chapitre"] = 2; Etat.sauve(); main._choix("continue")
	else: main._choix("nouvelle")
	Engine.time_scale = v; Engine.physics_ticks_per_second = int(60 * maxf(1.0, v * .5)); Engine.max_physics_steps_per_frame = 40; Engine.max_fps = 0; t0 = Time.get_ticks_msec(); set_meta("v", v)
func _process(dt: float) -> void:
	if jeu == null or jeu.recit == null or not jeu.en_jeu: return
	if Engine.time_scale == 1.0: Engine.time_scale = get_meta("v", 6.0)
	var e := int(Etat.partie["etape"]); _ec += dt; _ip -= dt
	if OS.has_environment("VUES") and _ip < 0.0 and (not OS.has_environment("GUEULE") or jeu.devore_en_cours): _ip = float(OS.get_environment("PAS")) if OS.has_environment("PAS") else 5.0; _photo()
	if e != _e:
		if _e >= 0: print("  étape %d %s finie en %.0f s de jeu" % [_e, jeu.recit.ETAPES[_e], _ec])
		_e = e; _ec = 0.0
		if e >= fin: _bilan(true); return
	if OS.has_environment("FIN") and (Time.get_ticks_msec() - t0) / 1000.0 > float(OS.get_environment("FIN")): _bilan(true); return
	if _ec > (1500.0 if e == 16 else (900.0 if e > 21 else 260.0)): print("BLOQUÉ à l'étape %d %s, tache %s, joueuse %s objectif « %s »" % [e, jeu.recit.ETAPES[e], jeu.recit.tache, jeu.joueuse.global_position, jeu.hud._obj.text]); _bilan(false); return
	var j = jeu.joueuse; var t: Dictionary = jeu.recit.tache; j.commande = Vector2.ZERO; j.course = false; _k -= dt
	if t.has("oeuf"):
		_oeuf -= dt
		if _oeuf < 0.0: _oeuf = .4; var s := get_viewport().get_visible_rect().size; t.oeuf.tape(s * Vector2(randf_range(.35, .65), randf_range(.3, .6)))
	if not jeu.hud._choix.is_empty(): jeu.hud.repond(int(t.get("choix", 0)))
	if j.bloquee: _lache(); return
	j.saut = false
	if t.has("fin"): _bilan(true); return
	if t.has("ville"): _ville(t.ville, dt); return
	if t.has("globe"):
		var a = t.globe; var d: Vector3 = a.but.normalized(); if a.u.angle_to(d) < .22: if _k < 0.0: _k = .9; jeu.presse("action"); return
		var m: Vector3 = (d - a.u * d.dot(a.u)).normalized(); j.commande = Vector2(m.dot(a.f.cross(a.u).normalized()), m.dot(a.f)); return
	if t.has("astre"):
		var a = t.astre; if a.but == null: return
		var d: Vector3 = a.b.inverse() * (a.but - a.pos); var l: float = d.length(); d = d.normalized(); j.commande = Vector2(clampf(d.x * 3.0, -1, 1), clampf(d.y * 3.0, -1, 1)) if d.z < 0.0 else Vector2(signf(d.x), 0); j.saut = l > t.get("r", 0.0) * 2.0 and d.z < -.8
		if l < t.get("r", 0.0) and _k < 0.0: _k = .7; jeu.presse("action")
		return
	if t.has("vole"): j.commande = Vector2(.15, 1); j.saut = fmod(_ec, 1.1) > .12 if j.is_on_floor() or j.velocity.y < .5 or j.souffle > .5 else false; return
	if t.has("suit"): var w: Vector3 = t.suit - j.global_position; j.commande = Vector2(w.x, -w.z).normalized().rotated(-jeu.vue.lacet) * (1.0 if w.length() > 6.0 else .4); j.saut = w.y > .5; if jeu.a_portee() and _k < 0.0 and _ec > 40.0: _k = 4.0; jeu.presse("action")
	if t.has("suit"): return
	if t.has("va") and t.va != null:
		var p: Vector3 = t.va.global_position if t.va is Node3D else t.va
		if Vector2(p.x - j.global_position.x, p.z - j.global_position.z).length() > float(t.r) * .85: _vers(p, dt); return
	if t.has("tient"):
		if not jeu._tient and jeu.a_portee() and _k < 0.0: _k = .3; jeu.presse("action")
	if t.has("grain") or t.has("ver"):
		if not jeu._vers.is_empty() and t.has("ver"): _bec(jeu._vers[0][1], dt)
		elif t.has("ver"):
			if j.geste == "" and _k < 0.0: _k = .2; jeu.presse("gratte")
		else: var i: int = jeu.fx.proche(j.global_position, 20.0); if i >= 0: _bec(jeu.fx.grains[i], dt)
	if t.has("duel") and t.get("pret", false): jeu.presse("action")
	if t.has("gratte"): if j.geste == "" and _k < 0.0: _k = .2; jeu.presse("gratte")
	if t.has("proie") and is_instance_valid(t.proie):
		if jeu.proie_proche():
			if _k < 0.0: _k = .3; jeu.presse("action")
		else: _vers(t.proie.global_position, dt)
	if t.has("poule") and j.geste == "" and _k < 0.0: _k = .6; jeu.presse("action")
	if t.has("libre"):
		_iv -= dt
		if _iv < 0.0: _iv = 60.0; print("    %.0f s : %s, but %s, graines %s, renards %s, faim %.2f" % [_ec, j.global_position.snappedf(.1), jeu.hud.but, Etat.partie["graines"], Etat.partie["devores"], Etat.partie["faim"]])
		if jeu.hud.but != null and not jeu.graines.is_empty():
			if jeu.a_portee():
				if _k < 0.0: _k = .5; jeu.presse("action")
			else: j.course = true; _vers(_contourne(jeu.hud.but, dt), dt)
		
## VUES=planche.png PAS=secondes : une photo du jeu à intervalle régulier.
func _photo() -> void:
	await RenderingServer.frame_post_draw; var g := get_viewport().get_texture().get_image(); g.convert(Image.FORMAT_RGB8); g.resize(960, 540, Image.INTERPOLATE_LANCZOS); _im.append(g)
	if _im.size() > (int(OS.get_environment("MAXI")) if OS.has_environment("MAXI") else 12): _im.pop_front()
func _planche() -> void:
	if _im.is_empty(): return
	var p := Image.create(1920, 540 * ceili(_im.size() / 2.0), false, Image.FORMAT_RGB8)
	for i in _im.size(): p.blit_rect(_im[i], Rect2i(0, 0, 960, 540), Vector2i(i % 2 * 960, i / 2 * 540))
	p.save_png(OS.get_environment("VUES"))
func _lache() -> void: if jeu._tient: jeu.relache("action")
func _bec(p: Vector3, dt: float) -> void:
	var j = jeu.joueuse
	if Vector2(p.x - j.point_bec().x, p.z - j.point_bec().z).length() < .5 * j.ech + .06 and j.geste == "":
		if _k < 0.0: _k = .15; jeu.presse("action")
	elif j.geste == "": _vers(p, dt, .5)
var _chemin: Array = []
var _cible := Vector3.INF
## Contournement : pas de progrès en 7 s, on part ailleurs quelques secondes.
var _pt := 0.0; var _pd := 1e9; var _det := Vector3.INF; var _dt := 0.0
func _contourne(p: Vector3, dt: float) -> Vector3:
	var o: Vector3 = jeu.joueuse.global_position; var d := Vector2(p.x - o.x, p.z - o.z).length(); _dt -= dt
	if jeu.ici == "ferme" and Rect2(14, -44, 15, 11).has_point(Vector2(o.x, o.z)) and not Rect2(14, -44, 15, 11).has_point(Vector2(p.x, p.z)): return Vector3(20.5, 0, -30)      # la grange : on sort par la porte
	if _dt > 0.0 and _det.is_finite(): return _det
	_det = Vector3.INF; _pt += dt
	if _pt > 7.0:
		if d > _pd - 1.0 and d > 3.0: _det = o + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 16.0; _dt = randf_range(4.0, 8.0); _pd = 1e9
		else: _pd = d
		_pt = 0.0
	return p
var _monte := false
func _vers(p: Vector3, dt: float, m := 1.0) -> void:
	var j = jeu.joueuse; var q := p; var o: Vector3 = j.global_position; var dedans: bool = o.y > .45 and absf(o.x) < 3.2 and absf(o.z) < 2.2; var veut: bool = p.y > .45 and absf(p.x) < 3.2 and absf(p.z) < 2.2
	var tr: Vector3 = jeu.lieu("trappe"); var pied := Vector3(tr.x, 0, tr.z + 2.6)
	if dedans != veut:
		if dedans: q = tr if absf(o.x - tr.x) > .22 and o.z < tr.z - .25 else pied
		else:
			if o.y > .12 or Vector2(o.x - pied.x, o.z - pied.z).length() < .25: _monte = true      # bien en face de la rampe : on ne recule plus
			elif absf(o.x - pied.x) > .45 or o.z > pied.z + 1.0 or o.z < 2.2: _monte = false
			q = Vector3(tr.x, 0, tr.z - .9) if _monte else pied
	var d := q - o; d.y = 0; j.commande = Vector2(d.x, -d.z).normalized().rotated(-jeu.vue.lacet) * m
	_immo = _immo + dt if o.distance_to(_dern) < .02 * j.ech * Engine.time_scale else 0.0; _dern = o
	if _immo > 1.2: j.commande = j.commande.rotated(1.3 if fmod(_immo, 4.0) < 2.6 else -1.3); j.saut = fmod(_immo, 1.0) < .5
	else: j.saut = false
var _g0 := 0.0; var _gt := 0.0
func _ville(g, dt: float) -> void:
	var j = jeu.joueuse; if g.but != null: _vers(g.but, dt)
	if _k < 0.0: _k = .75; jeu.presse("action"); if randf() < .15: jeu.presse("gratte")
	j.saut = j.saut and not j.en_vol; _gt += dt
	if _gt > 20.0: _gt = 0.0; print("    %.0f s : %s  taille %.1f  points %.0f/%.0f  vie %.2f  but %s  %s" % [_ec, j.global_position.snappedf(.1), g._taille, g.pts, g.besoin, g.vie, g.but, g.bilan])
func _bilan(b: bool) -> void:
	print("%s en %.0f s réelles ; partie %s" % ["RÉUSSI" if b else "ÉCHEC", (Time.get_ticks_msec() - t0) / 1000.0, JSON.stringify(Etat.partie)]); _planche(); set_process(false); get_tree().quit(0 if b else 1)
