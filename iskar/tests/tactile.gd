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
	# Prises multiples, lancer et tracé au doigt
	j._partie += 1; j.libre = false; j.vider(); j.debuter(j.monde.sol(Vector3(0, 0, 196)) + Vector3.UP * 0.1, 0.0); if jo.vol: jo.sauter()
	for i in 3: var e := Engin.creer("voiture", j.monde.sol(Vector3(i * 4 - 4, 0, 178)) + Vector3.UP * 1.2, 0.3 * i); j.scene.add_child(e)
	await get_tree().create_timer(0.8).timeout; await doigt(2, h._pos("emprise"), true); await doigt(2, h._pos("emprise"), false); await get_tree().create_timer(0.8).timeout; var n1 := jo.tenus.size(); ok(n1 >= 1, "emprise : %d objet(s) tenu(s)" % n1)
	await doigt(2, h._pos("emprise"), true); await doigt(2, h._pos("emprise"), false); await get_tree().create_timer(0.8).timeout; var n2 := jo.tenus.size(); ok(n2 > n1, "deuxième emprise sans lâcher la première : %d" % n2)
	await doigt(2, h._pos("lancer"), true); await doigt(2, h._pos("lancer"), false); await get_tree().create_timer(0.25).timeout; ok(jo.tenus.size() == n2 - 1, "lancer : un appui, un objet (reste %d)" % jo.tenus.size())
	var so := []; for i in 3: so.append(j._soldat(Vector2(i * 5 - 5, 172), true)); so[-1].set_physics_process(false)
	await get_tree().create_timer(0.3).timeout; jo.flux = Etat.flux_max(); await doigt(2, h._pos("fil"), true); await doigt(2, h._pos("fil"), false); ok(jo.trace and Engine.time_scale < 0.2, "tracer : le temps ralentit (%.2f)" % Engine.time_scale)
	var pa := []; for i in 13: var u := i / 6.0; var g0 := mini(int(u), 1); pa.append(jo.cam.unproject_position(so[g0].centre().lerp(so[g0 + 1].centre(), u - g0)))
	await get_tree().create_timer(0.5, true, false, true).timeout; await doigt(3, pa[0], true); for i in range(1, 13): await glisse(3, pa[i], pa[i] - pa[i - 1])
	ok(h._trait.size() > 5, "le doigt dessine : %d points" % h._trait.size()); await doigt(3, pa[12], false); await get_tree().create_timer(2.5).timeout; var tb := so.filter(func(q): return not is_instance_valid(q) or not q.vivant).size(); ok(tb >= 2, "soldats transpercés sur le tracé : %d / 3" % tb); ok(not jo.trace and Engine.time_scale > 0.9, "le temps reprend")
	for a in h.B: for b in h.B: if a < b and h._pos(a).distance_to(h._pos(b)) < h.B[a][2] + h.B[b][2]: ok(false, "boutons qui se touchent : " + a + " / " + b)
	h.retour(); await get_tree().create_timer(0.2, true).timeout; ok(get_tree().paused, "retour ouvre la pause"); h.retour(); await get_tree().create_timer(0.2, true).timeout; ok(not get_tree().paused, "retour referme la pause")
	if OS.get_cmdline_user_args().size(): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	Etat.sauver(); var n := Etat.niveau; var x := Etat.xp; Etat.sauver_actif = false; Etat.nouveau(); Etat.sauver_actif = true; Etat.charger(); ok(Etat.niveau == n and Etat.xp == x and Etat.etape == 2, "sauvegarde relue : niveau %d, étape %d" % [Etat.niveau, Etat.etape])
	j.jouer(false); await get_tree().create_timer(2).timeout; ok(j.en_jeu and jo.actif, "reprise de partie")
	j.jouer(true); await get_tree().create_timer(3).timeout; h.passer = true; for i in 100: await get_tree().create_timer(0.1).timeout; h.passer = true; if j.en_jeu: break
	h.passer = false; await get_tree().create_timer(1).timeout; ok(j.en_jeu and Etat.etape == 1 and jo.actif, "film passé, évasion lancée"); print("RÉSULTAT ", "TOUT BON" if ko == 0 else "%d DÉFAUT(S)" % ko); get_tree().quit(ko)
