extends Node
## vue_vol <png> [taille] : décollage dans la cour, montée, virage, planer, atterrissage ; une photo toutes les 1,5 s.
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var im: Array = []; load("res://scripts/main.gd").rapide = true; var main = load("res://main.tscn").instantiate(); add_child(main)
	while main.jeu == null or not main.jeu.pret or main.etat != "titre": await get_tree().process_frame
	var jeu = main.jeu; var j = jeu.joueuse; main.menus.ferme(); Etat.partie["graines"] = 7; jeu.aspect(); if a.size() > 2: j.taille(float(a[2]))
	jeu.hud.visible = false; jeu.robot = true; jeu.heure = 19.3; j.bloquee = false; j.place(jeu.pose(Vector3(6, 0, 8)) + Vector3.UP * .1, PI); jeu.vue.derriere(PI); jeu.vue.rend(); j.ailes = 999.0
	var t := 0.0; var p := 0.0
	while im.size() < 10:
		await get_tree().process_frame; var dt := get_process_delta_time(); t += dt; p -= dt
		j.commande = Vector2(.5 if t > 5.0 and t < 8.0 else 0.0, 1.0); j.saut = t > .6 and (t < 5.0 or t > 7.0 and t < 9.0) and fmod(t, .9) > .1
		if p < 0.0: p = 1.5; await RenderingServer.frame_post_draw; var g := get_viewport().get_texture().get_image(); g.convert(Image.FORMAT_RGB8); g.resize(960, 540, Image.INTERPOLATE_LANCZOS); im.append(g); print("%.1f s  %s  vol %s  v %.1f" % [t, j.global_position.snappedf(.1), j.en_vol, j.velocity.length()])
	var pl := Image.create(1920, 540 * ceili(im.size() / 2.0), false, Image.FORMAT_RGB8)
	for i in im.size(): pl.blit_rect(im[i], Rect2i(0, 0, 960, 540), Vector2i(i % 2 * 960, i / 2 * 540))
	pl.save_png(a[1]); get_tree().quit()
