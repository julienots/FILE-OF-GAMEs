extends Node
## Deux pouces en même temps, tous les boutons, le bouton retour d'Android, la pause au changement d'application, une sauvegarde abîmée.
var m; var echecs := 0
func ok(b: bool, t: String): print("  " if b else "ECHEC ", t); if not b: echecs += 1
func doigt(i: int, p: Vector2, bas: bool):
	var e := InputEventScreenTouch.new(); e.index = i; e.position = get_viewport().get_final_transform() * p; e.pressed = bas; Input.parse_input_event(e)
func glisse(i: int, p: Vector2):
	var e := InputEventScreenDrag.new(); e.index = i; e.position = get_viewport().get_final_transform() * p; Input.parse_input_event(e)
func im(n: int): for i in n: await get_tree().process_frame
func tape(k: String): 
	var p = m.hud.get_global_transform_with_canvas() * m.hud.boutons[k][0]
	doigt(5, p, true); await im(3); doigt(5, p, false); await im(3)
func _ready():
	get_window().size = Vector2i(2400, 1080) if OS.get_cmdline_user_args().size() > 1 else Vector2i(1280, 720)
	Etat.nouvelle()
	var M = load("res://scripts/main.gd"); M.lancer = "aucun"
	m = load("res://main.tscn").instantiate(); m.robot = true; add_child(m)
	while m.etat != "attente": await get_tree().process_frame
	m.commencer("nuit"); m.joueur.placer(Vector3(0, 0, Village.zr(0)))
	await im(10); print("fenêtre ", get_window().size, " écran de jeu ", m.hud.size)
	var j = m.joueur
	var p0: Vector3 = j.global_position; var l0: float = j.lacet
	doigt(0, Vector2(200, 520), true); await im(2); glisse(0, Vector2(200, 430))
	doigt(1, Vector2(800, 300), true); await im(2)
	for i in 40: glisse(1, Vector2(800 + i * 4, 300)); glisse(0, Vector2(200, 430)); await im(1)
	ok(j.global_position.distance_to(p0) > 0.4, "pouce gauche : avance de %.2f m" % j.global_position.distance_to(p0))
	ok(absf(j.lacet - l0) > 0.4, "pouce droit en même temps : tourne de %.2f rad" % (j.lacet - l0))
	doigt(1, Vector2.ZERO, false); await im(2)
	ok(m.hud.pouce.length() > 0.5, "lever le droit garde le gauche")
	doigt(0, Vector2.ZERO, false); await im(3)
	ok(m.hud.pouce == Vector2.ZERO and j.entree == Vector2.ZERO, "tout lâcher arrête")
	var e0: float = j.essence
	await tape("apparition"); ok(j.essence < e0 - 20, "Apparaître coûte de l'essence")
	j.essence = 100; await tape("murmure"); ok(j.recharge["murmure"] > 0, "Murmurer")
	var y0: float = j.global_position.y
	var ph = m.hud.get_global_transform_with_canvas() * m.hud.boutons["haut"][0]
	doigt(6, ph, true); await im(60); doigt(6, ph, false); await im(2)
	ok(j.global_position.y > y0 + 0.4, "monter : %.2f m" % (j.global_position.y - y0))
	var ma = m.village.maisons[0]
	var ob = null
	for o in ma.objets: if ob == null and o.dispo() and o.genre != "porte": ob = o
	j.placer(ob.point() - Vector3.UP * 1.2 + Vector3(0.3, 0, 0.3)); await im(20)
	ok(j.cible != null, "un objet est visé : %s" % j.verbe())
	var n0: int = Etat.stats["objets"]; await tape("hanter"); ok(Etat.stats["objets"] == n0 + 1, "hanter agit")
	await tape("pause"); ok(m.fige and m.menus.page == "pause", "pause")
	var t0: float = m.temps; await im(20); ok(m.temps == t0, "le temps s'arrête")
	m._notification(NOTIFICATION_WM_GO_BACK_REQUEST); await im(3); ok(not m.fige, "retour reprend")
	await tape("livre"); ok(m.menus.page == "livre", "livre"); m._notification(NOTIFICATION_WM_GO_BACK_REQUEST); await im(3); ok(not m.fige, "retour ferme le livre")
	doigt(0, Vector2(200, 520), true); await im(2); glisse(0, Vector2(200, 430)); await im(2)
	m._notification(NOTIFICATION_APPLICATION_PAUSED); await im(3); ok(m.fige and m.hud.pouce == Vector2.ZERO, "changer d'application met en pause et lâche tout"); m.reprendre_jeu(); doigt(0, Vector2.ZERO, false)
	# boutons : assez gros, dans l'écran, sans se chevaucher
	var ks: Array = m.hud.boutons.keys()
	for a in ks:
		var q = m.hud.boutons[a]
		ok(q[1] * 2 >= 44 and Rect2(Vector2.ZERO, m.hud.size).grow(-q[1] * 0.9).has_point(q[0]), "bouton %s : %d px" % [a, q[1] * 2])
		for b in ks: if a < b and (q[0] - m.hud.boutons[b][0]).length() < (q[1] + m.hud.boutons[b][1]) * 0.98: ok(false, "%s chevauche %s" % [a, b])
	# sauvegarde abîmée
	Etat.jour = 3; Etat.effroi = 77; Etat.sauver(); Etat.sauver()
	var f := FileAccess.open(Etat.FICHIER, FileAccess.WRITE); f.store_string("{\"v\":1,\"jou"); f.close()
	Etat.nouvelle(); ok(Etat.charger() and Etat.jour == 3 and Etat.effroi == 77, "fichier abîmé : la copie de secours reprend")
	for g in [Etat.FICHIER, Etat.FICHIER + ".bak"]: f = FileAccess.open(g, FileAccess.WRITE); f.store_string("n'importe quoi"); f.close()
	ok(not Etat.existe() and not Etat.charger(), "tout est abîmé : on repart proprement")
	print("RESULTAT ", "OK" if echecs == 0 else "%d echecs" % echecs); get_tree().quit()
