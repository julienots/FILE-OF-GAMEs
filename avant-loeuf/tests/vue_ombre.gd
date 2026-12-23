extends Node
## vue_ombre <png> : la scène de l’ombre sur le mur, image par image, et un plan large au milieu.
func _ready() -> void:
	var im: Array = []; load("res://scripts/main.gd").rapide = true; var main = load("res://main.tscn").instantiate(); add_child(main)
	while main.jeu == null or not main.jeu.pret or main.etat != "titre": await get_tree().process_frame
	var jeu = main.jeu; main.menus.ferme(); Etat.nouvelle(); Etat.partie["graines"] = 7; Etat.partie["devores"] = 4; jeu.robot = true; jeu.hud.visible = true; jeu.en_jeu = true
	var r = load("res://scripts/recit_suite.gd").new(); r.jeu = jeu; jeu.add_child(r); jeu.recit = r; r.j = jeu.joueuse; r.hud = jeu.hud; r.vue = jeu.vue; r._nuit_ferme(Vector3(17, 0, -7), 0.0); jeu.monde.fenetres(false); var fait := [false]; var f = jeu.fermier; jeu.montre(f, jeu.pose(Vector3(25, 0, -5)), 0.0)
	(func(): await r._ombre(f); fait[0] = true).call(); var t := 0.0
	var t0 := Time.get_ticks_msec()
	while not fait[0] and im.size() < 8:
		await get_tree().create_timer(1.6).timeout; await RenderingServer.frame_post_draw; var g := get_viewport().get_texture().get_image(); g.convert(Image.FORMAT_RGB8); g.resize(960, 540, Image.INTERPOLATE_LANCZOS); im.append(g); print("image %d à %.1f s, %d ips" % [im.size(), (Time.get_ticks_msec() - t0) / 1000.0, Engine.get_frames_per_second()])
		if im.size() == 99:
			var c = jeu.vue; var a: Transform3D = c.global_transform; c.set_process(false); c.global_position = jeu.joueuse.global_position + Vector3(-3.5, 2.6, 3.0); c.look_at(jeu.joueuse.global_position + Vector3(1.5, .6, 0)); await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw; g = get_viewport().get_texture().get_image(); g.convert(Image.FORMAT_RGB8); g.resize(960, 540); im.append(g); c.global_transform = a; c.set_process(true); print("poule %s ech %.2f, fermier %s" % [jeu.joueuse.global_position, jeu.joueuse.ech, f.global_position])
		_ecrit(im)
	get_tree().quit()
func _ecrit(im: Array) -> void:
	var pl := Image.create(1920, 540 * ceili(im.size() / 2.0), false, Image.FORMAT_RGB8)
	for i in im.size(): pl.blit_rect(im[i], Rect2i(0, 0, 960, 540), Vector2i(i % 2 * 960, i / 2 * 540))
	pl.save_png(OS.get_cmdline_user_args()[1])
