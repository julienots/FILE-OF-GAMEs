extends Node
## Doigts simulés : manche, caméra, boutons, deux doigts, pause, retour Android, sauvegarde, reprise, fichier abîmé, formats d'écran.
var n := 0
var rate := 0
func v(nom: String, ok: bool) -> void: n += 1; rate += 0 if ok else 1; print(("ok   " if ok else "RATÉ ") + nom)
func doigt(i: int, p: Vector2, bas := true) -> void: var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = bas; get_viewport().push_input(e, true)
func glisse(i: int, p: Vector2, d: Vector2) -> void: var e := InputEventScreenDrag.new(); e.index = i; e.position = p; e.relative = d; get_viewport().push_input(e, true)
func att(t: float) -> void: await get_tree().create_timer(t, true, false, true).timeout
func _ready() -> void:
	load("res://scripts/main.gd").rapide = true; var main = load("res://main.tscn").instantiate(); add_child(main)
	while main.jeu == null or not main.jeu.pret or main.etat != "titre": await get_tree().process_frame
	var jeu = main.jeu; var h = jeu.hud; Etat.nouvelle(); Etat.partie["etape"] = 4; Etat.partie["chapitre"] = 2; Etat.sauve(); v("sauvegarde écrite", Etat.existe()); main._choix("continue"); await att(8.0)
	var j = jeu.joueuse; while j.bloquee: await att(.2)
	v("HUD visible", h.actif and not h.bandes); var a: Vector3 = j.global_position; doigt(0, Vector2(200, 560)); glisse(0, Vector2(200, 480), Vector2(0, -80)); await att(1.0); v("le manche fait avancer", j.global_position.distance_to(a) > .6)
	var l: float = jeu.vue.lacet; doigt(1, Vector2(800, 300)); glisse(1, Vector2(900, 300), Vector2(100, 0)); await att(.1); v("deux doigts : caméra pendant la course", absf(jeu.vue.lacet - l) > .2 and j.commande.length() > .5); doigt(1, Vector2(900, 300), false); doigt(0, Vector2(200, 480), false); await att(.5); v("doigt levé : arrêt", j._v() < .05 and j.commande == Vector2.ZERO)
	var y: float = j.global_position.y; doigt(2, h._boutons.saut.pos); await att(.35); v("battre des ailes décolle", j.global_position.y > y + .08); doigt(2, h._boutons.saut.pos, false); await att(1.2); v("retombe au sol", j.is_on_floor())
	doigt(3, h._boutons.action.pos); await att(.1); v("picorer", j.geste == "picore"); doigt(3, h._boutons.action.pos, false); await att(.8); doigt(3, h._boutons.gratte.pos); await att(.1); v("gratter", j.geste == "gratte"); doigt(3, h._boutons.gratte.pos, false); await att(1.3)
	doigt(0, Vector2(200, 560)); glisse(0, Vector2(200, 480), Vector2(0, -80)); await att(.2); doigt(4, h._boutons.pause.pos); await att(.2); v("pause", get_tree().paused and main.menus.page == "pause"); a = j.global_position; await att(.4); v("tout est figé en pause", j.global_position == a); v("doigts relâchés par la pause", h._doigts.is_empty()); main._recule(); await att(.2); v("retour Android reprend", not get_tree().paused); await att(.4); v("pas de course fantôme", j.commande == Vector2.ZERO)
	main._recule(); await att(.1); v("retour Android met en pause", get_tree().paused); main.menus.reglages("pause"); main._recule(); v("retour depuis réglages", main.menus.page == "pause"); main._choix("titre"); await att(1.6); v("retour au titre", main.etat == "titre" and main.menus.page == "titre")
	main._choix("continue"); await att(1.5); v("reprise à la bonne étape", int(Etat.partie["etape"]) == 4 and main.etat == "jeu"); main._choix("titre"); await att(1.6)
	var f := FileAccess.open(Etat.FICHIER, FileAccess.WRITE); f.store_string("{abîmé"); f.close(); v("fichier abîmé : la copie de secours sert", Etat.charge() and int(Etat.partie["etape"]) == 4)
	for t in [Vector2i(1280, 720), Vector2i(1560, 720), Vector2i(1600, 720), Vector2i(1024, 768)]:
		get_window().size = t; get_window().content_scale_size = Vector2i(1280, 720); await att(.2); h._range(); var s := get_viewport().get_visible_rect(); var ok := true; for b in h._boutons: ok = ok and s.grow(-h._boutons[b].r + 8).has_point(h._boutons[b].pos)
		v("boutons dans l'écran %s" % t, ok)
	var petit := 999.0; var choc := false
	for b in h._boutons:
		petit = minf(petit, h.zone(h._boutons[b]) * 2)
		for c in h._boutons: choc = choc or (b != c and h._boutons[b].pos.distance_to(h._boutons[c].pos) < h.zone(h._boutons[b]) + h.zone(h._boutons[c]) - 26.0)
	var dp := petit * 384.0 / 720.0; v("zones tactiles d'au moins 48 dp (%.0f dp sur un écran de 384 dp de haut)" % dp, dp >= 48.0); v("boutons qui ne se marchent pas dessus", not choc); print("%d essais, %d ratés" % [n, rate]); get_tree().quit(rate)
