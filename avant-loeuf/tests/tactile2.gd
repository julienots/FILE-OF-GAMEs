extends Node
## Doigts simulés, suite : sauvegarde de la 0.1.1, menu Chapitres, choix, décollage, Battre tenu, retour au titre depuis l’espace. Argument facultatif : image du menu.
var n := 0
var rate := 0
func v(nom: String, ok: bool) -> void: n += 1; rate += 0 if ok else 1; print(("ok   " if ok else "RATÉ ") + nom)
func doigt(i: int, p: Vector2, bas := true) -> void: var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = bas; get_viewport().push_input(e, true)
func glisse(i: int, p: Vector2, d: Vector2) -> void: var e := InputEventScreenDrag.new(); e.index = i; e.position = p; e.relative = d; get_viewport().push_input(e, true)
func att(t: float) -> void: await get_tree().create_timer(t, true, false, true).timeout
func jusqua(f: Callable, t := 40.0) -> bool:
	while t > 0.0 and not f.call(): t -= .1; await att(.1)
	return f.call()
func _ready() -> void:
	load("res://scripts/main.gd").rapide = true; var main = load("res://main.tscn").instantiate(); add_child(main)
	while main.jeu == null or not main.jeu.pret or main.etat != "titre": await get_tree().process_frame
	var jeu = main.jeu; var h = jeu.hud; var j = jeu.joueuse; Engine.time_scale = 3.0
	var f := FileAccess.open(Etat.FICHIER, FileAccess.WRITE); f.store_string(JSON.stringify({"version": 1, "chapitre": 5, "etape": 16, "heure": 14.0, "jour": 3, "faim": .6, "forme": 1.0, "grains": 30, "oeufs": 1, "rang": 4, "devores": 5, "graines": 7, "perdues": 1, "pos": [30.0, 0.0, 20.0], "vu": {"dehors": 1, "partis": ["Rousse"]}})); f.close()
	main._choix("continue"); v("une partie finie en 0.1.1 enchaîne sur le fermier", await jusqua(func(): return int(Etat.partie["etape"]) == 17)); main._choix("titre"); await jusqua(func(): return main.etat == "titre"); await att(.5)
	v("aucun carton ne reste sur le titre", h._carton.modulate.a < .01); main.menus.chapitres(); await att(.6); v("menu Chapitres ouvert", main.menus.page == "chapitres"); var bs: Array = main.menus._b.find_children("*", "Button", true, false); v("6 chapitres ouverts sur 10", bs.size() == 11 and bs.filter(func(b): return b.disabled).size() == 4); var s := get_viewport().get_visible_rect(); v("tout tient dans l’écran", bs.all(func(b): return s.encloses(b.get_global_rect()))); v("boutons d’au moins 48 px", bs.all(func(b): return b.size.y >= 48.0))
	if OS.get_cmdline_user_args().size() > 1: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[1])
	main._recule(); v("retour au titre", main.menus.page == "titre")
	main._choix("chapitre:19"); await jusqua(func(): return jeu.recit != null and jeu.recit.tache.has("va")); Engine.time_scale = 6.0
	var ok := await jusqua(func():
		var t: Dictionary = jeu.recit.tache; if t.has("va") and not j.bloquee: var d: Vector3 = t.va - j.global_position; j.commande = Vector2(d.x, -d.z).normalized().rotated(-jeu.vue.lacet)
		return not h._choix.is_empty() and h._choix_a > .9)
	v("le choix s’affiche", ok); var q: Rect2 = h._rect_choix(0); v("réponses dans l’écran, assez grandes", s.encloses(q) and s.encloses(h._rect_choix(1)) and q.size.y >= 48.0); doigt(0, q.get_center()); doigt(0, q.get_center(), false); await att(.3); v("le doigt choisit", Etat.partie["bulle"] == "laissee"); Engine.time_scale = 1.0
	main._choix("titre"); await jusqua(func(): return main.etat == "titre"); await att(.3); main._choix("chapitre:20"); await jusqua(func(): return jeu.recit != null and jeu.recit.tache.has("vole") and not j.bloquee); await att(3.0); doigt(0, Vector2(200, 560)); glisse(0, Vector2(200, 470), Vector2(0, -90)); await att(.5); doigt(2, h._boutons.saut.pos); v("courir et tenir Battre fait décoller", await jusqua(func(): return j.en_vol, 4.0)); await att(1.0); v("elle monte", j.global_position.y - jeu.haut(j.global_position.x, j.global_position.z) > 1.0)
	doigt(2, h._boutons.saut.pos, false); v("relâcher la fait planer puis se poser", await jusqua(func(): return not j.en_vol, 25.0)); doigt(0, Vector2(200, 470), false)
	main._choix("titre"); await jusqua(func(): return main.etat == "titre"); await att(.3); main._choix("chapitre:28"); v("l’espace se charge", await jusqua(func(): return jeu.ici == "espace" and jeu.recit.tache.has("astre"))); var a = jeu.recit.tache.astre; var b0: Basis = a.b; doigt(0, Vector2(200, 560)); glisse(0, Vector2(280, 560), Vector2(80, 0)); await att(1.2); v("le manche tourne dans l’espace", b0.z.angle_to(a.b.z) > .3); doigt(0, Vector2(280, 560), false)
	main._choix("titre"); await jusqua(func(): return main.etat == "titre" and jeu.monde.is_inside_tree()); await att(.5); v("retour à la ferme depuis l’espace", jeu.ici == "ferme" and main.etat == "titre" and jeu.monde.is_inside_tree() and jeu.ciel.is_inside_tree() and not jeu.vue.tenu and j.is_physics_processing())
	print("%d essais, %d ratés" % [n, rate]); get_tree().quit(1 if rate else 0)
