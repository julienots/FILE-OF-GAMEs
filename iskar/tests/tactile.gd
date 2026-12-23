extends Node
## Vérifie le tactile (deux pouces), le bouton retour, la sauvegarde et la reprise. godot tests/tactile.tscn [-- capture.png]
var j: Jeu; var ko := 0
func ok(b: bool, t: String) -> void: print(("OK  " if b else "KO  ") + t); ko += 0 if b else 1
func doigt(i: int, p: Vector2, b: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = p * _k(); e.pressed = b; Input.parse_input_event(e); await get_tree().process_frame; await get_tree().process_frame
func glisse(i: int, p: Vector2, r: Vector2) -> void:
	var e := InputEventScreenDrag.new(); e.index = i; e.position = p * _k(); e.relative = r * _k(); Input.parse_input_event(e); await get_tree().process_frame; await get_tree().process_frame
func _k() -> float: return get_window().size.y / get_viewport().get_visible_rect().size.y
func _ready() -> void:
	print("fenêtre ", get_window().size, " repère ", get_viewport().get_visible_rect().size)
	Etat.nouveau(); Etat.etape = 2; Etat.gagner(3000); j = load("res://main.tscn").instantiate(); get_tree().root.add_child.call_deferred(j); await j.ready; await get_tree().create_timer(1).timeout; j.jouer(false); await get_tree().create_timer(2.5).timeout
	var h := j.hud; var jo := j.joueur; var T := h.taille()
	await doigt(0, Vector2(150, T.y - 150), true); await glisse(0, Vector2(150, T.y - 220), Vector2(0, -70)); ok(jo.dep.y > 0.8, "manche : avancer " + str(jo.dep))
	var l := jo.lacet; await doigt(1, Vector2(T.x * 0.6, 250), true); await glisse(1, Vector2(T.x * 0.6 + 80, 250), Vector2(80, 0)); ok(absf(jo.lacet - l) > 0.1, "caméra au deuxième doigt %.3f -> %.3f %s" % [l, jo.lacet, h._doigts]); ok(jo.dep.y > 0.8, "le manche tient pendant la caméra"); await doigt(1, Vector2(T.x * 0.6, 250), false)
	await doigt(2, h._pos("eclats"), true); ok(jo.tient_eclats, "éclats maintenus"); await doigt(2, h._pos("eclats"), false); ok(not jo.tient_eclats, "éclats relâchés")
	await doigt(2, h._pos("bouclier"), true); ok(jo.veut_bouclier, "bouclier"); await doigt(2, h._pos("bouclier"), false)
	var v := jo.vol; await doigt(2, h._pos("vol"), true); await doigt(2, h._pos("vol"), false); await get_tree().create_timer(0.3).timeout; ok(jo.vol != v, "envol " + str(v) + " -> " + str(jo.vol))
	await doigt(0, Vector2(150, T.y - 220), false); ok(jo.dep == Vector2.ZERO, "manche relâché")
	for a in h.B: for b in h.B: if a < b and h._pos(a).distance_to(h._pos(b)) < h.B[a][2] + h.B[b][2]: ok(false, "boutons qui se touchent : " + a + " / " + b)
	h.retour(); await get_tree().create_timer(0.2, true).timeout; ok(get_tree().paused, "retour ouvre la pause"); h.retour(); await get_tree().create_timer(0.2, true).timeout; ok(not get_tree().paused, "retour referme la pause")
	if OS.get_cmdline_user_args().size(): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	Etat.sauver(); var n := Etat.niveau; var x := Etat.xp; Etat.sauver_actif = false; Etat.nouveau(); Etat.sauver_actif = true; Etat.charger(); ok(Etat.niveau == n and Etat.xp == x and Etat.etape == 2, "sauvegarde relue : niveau %d, étape %d" % [Etat.niveau, Etat.etape])
	j.jouer(false); await get_tree().create_timer(2).timeout; ok(j.en_jeu and jo.actif, "reprise de partie")
	j.jouer(true); await get_tree().create_timer(3).timeout; h.passer = true; for i in 100: await get_tree().create_timer(0.1).timeout; h.passer = true; if j.en_jeu: break
	h.passer = false; await get_tree().create_timer(1).timeout; ok(j.en_jeu and Etat.etape == 1 and jo.actif, "film passé, évasion lancée"); print("RÉSULTAT ", "TOUT BON" if ko == 0 else "%d DÉFAUT(S)" % ko); get_tree().quit(ko)
