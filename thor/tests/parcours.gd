extends Node
## Du titre jusqu'au jeu par tous les chemins, au doigt, comme un joueur : la caméra doit suivre le héros et les commandes répondre. essai:parcours <libre|histoire|passe|continuer|voyage>
var m: Node; var j: Jeu; var ok := 0; var ko := 0
func att(x: float) -> void: await get_tree().create_timer(x, true, false, true).timeout
func ev(p: Vector2, on: bool, n := 0) -> void: var e := InputEventScreenTouch.new(); e.index = n; e.position = get_viewport().get_screen_transform() * p; e.pressed = on; Input.parse_input_event(e)
func gl(p: Vector2, r: Vector2, n := 0) -> void: var t := get_viewport().get_screen_transform(); var e := InputEventScreenDrag.new(); e.index = n; e.position = t * p; e.relative = t.basis_xform(r); Input.parse_input_event(e)
func v(n: String, c: bool, d = "") -> void:
	if c: ok += 1
	else: ko += 1
	print("ok   " if c else "ÉCHEC ", n, "  ", d)
func tape(p: Vector2) -> void: ev(p, true); await att(0.08); ev(p, false); await att(0.45)
func ligne(k: int) -> void: # touche la k-ième zone de la page, telle qu'elle est dessinée
	await att(0.3); var z: Array = m.menu._z; if k < 0: k += z.size()
	if k >= z.size(): v("zone %d absente page %s" % [k, m.menu.page], false, z.size()); return
	await tape(z[k].r.get_center())
func prete() -> void:
	await att(0.3); while not j.pret or m._occ or m.menu.charge >= 0.0: await get_tree().process_frame
	await att(0.4)
func controle(n: String) -> void:
	var t := j.thor; var c := j.cam; v(n + " : caméra derrière le héros", not c.film and c.global_position.distance_to(t.global_position + Vector3.UP * 1.6) < 9.0 and c.is_current() and t.corps.visible, [c.film, c.global_position.distance_to(t.global_position)])
	var e := get_viewport().get_visible_rect().size; var p := c.unproject_position(t.centre()); v(n + " : héros à l'écran", not c.is_position_behind(t.centre()) and Rect2(Vector2.ZERO, e).grow(-e.x * 0.1).has_point(p), p)
	var p0 := t.global_position; var c0 := c.global_position; var J := Vector2(e.x * 0.14, e.y * 0.72); ev(J, true); await att(0.05); gl(J + Vector2(0, -90), Vector2(0, -90)); await att(1.2); ev(J, false); await att(0.1)
	v(n + " : il marche et la caméra suit", t.global_position.distance_to(p0) > 2.0 and c.global_position.distance_to(c0) > 1.5, [t.global_position.distance_to(p0), c.global_position.distance_to(c0)])
	var l0 := c.lac; var q := Vector2(e.x * 0.55, e.y * 0.35); ev(q, true); for k in 8: gl(q + Vector2(k * 14, 0), Vector2(14, 0)); await get_tree().process_frame
	ev(q, false); await att(0.1); v(n + " : la caméra tourne au doigt", absf(angle_difference(l0, c.lac)) > 0.15, angle_difference(l0, c.lac))
func film_fini(passe: bool) -> void:
	var t := 0.0; while (j.film.actif or not j.film) and t < 90.0:
		if passe and t > 1.5: await tape(get_viewport().get_visible_rect().size * Vector2(0.5, 0.3))
		await att(0.25); t += 0.25
	v("la scène rend la main", not j.film.actif, "%.0f s" % t); await att(0.5)
func _ready() -> void:
	var quoi: String = OS.get_cmdline_user_args()[1]; Etat.r.vib = 0.0; Etat.r.qualite = 1; Etat.r.dyn = false; for k in 4: Etat.effacer(k)
	if quoi in ["continuer", "voyage"]: Etat.nouvelle(0, 1, quoi == "voyage"); Etat.s.etape = "coeurs" if quoi == "continuer" else Etat.s.etape; Etat.s.chap = 2; Etat.sauver(); Etat._bc.clear()
	m = load("res://main.tscn").instantiate(); add_child(m); j = m.jeu; m.titre(); await prete(); v("page titre", m.menu.page == "titre", m.menu.page); v("caméra du titre", j.cam.film, "")
	match quoi:
		"libre", "histoire", "passe":
			await ligne(1 if quoi == "libre" else 0); v("choix de la place", m.menu.page == "places", m.menu.page); await ligne(-1); v("difficulté", m.menu.page == "difficulte", m.menu.page); await ligne(-1); await prete()
			if quoi != "libre": await film_fini(quoi == "passe")
			else: v("mode libre", Etat.s.libre, "")
			await controle(quoi)
		"continuer": await ligne(0); await prete(); await controle("continuer")
		"voyage":
			await ligne(0); await prete(); await controle("libre repris")
			for k in ["racines", "sanctuaire", "monde"]:
				j.voyager(k); await att(1.0); await prete(); if j.film.actif: await film_fini(true)
				v("monde " + k, j.monde.nom == k, j.monde.nom); await controle(k)
	m.titre(); await prete(); v("retour au titre", m.menu.page == "titre" and j.cam.film, ""); await ligne(0); await prete(); if j.film.actif: await film_fini(true)
	await controle("reprise depuis le titre"); print("RÉSULTAT %s : %d réussis, %d ratés" % [quoi, ok, ko]); get_tree().quit()
