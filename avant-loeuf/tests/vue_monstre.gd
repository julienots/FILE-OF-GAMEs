extends Node
## vue_monstre <png> [heure] : le monstre à 14 m, dans le pré, de face, de dos, de profil, gueule ouverte, en vol.
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var im: Array = []; load("res://scripts/main.gd").rapide = true; var main = load("res://main.tscn").instantiate(); add_child(main)
	while main.jeu == null or not main.jeu.pret or main.etat != "titre": await get_tree().process_frame
	var jeu = main.jeu; main.menus.ferme(); Etat.nouvelle(); Etat.partie["graines"] = 7; Etat.partie["devores"] = 5; jeu.robot = true; jeu.hud.visible = false; jeu.heure = float(a[2]) if a.size() > 2 else 23.0; var j = jeu.joueuse
	var r = load("res://scripts/recit_suite.gd").new(); r.jeu = jeu; jeu.add_child(r); r.j = j; r.hud = jeu.hud; r.vue = jeu.vue; r._monstre(.7); j.taille(14.0 / .45); j.bloquee = true; j.place(jeu.pose(Vector3(-95, 0, -20)) + Vector3.UP * .3, .3); var e: float = j.ech; var c = jeu.vue
	for v in [[Vector3(.5, .22, -1.3), .32, 0.0], [Vector3(.9, .5, 1.0), .25, 0.0], [Vector3(-1.1, .12, -.45), .26, 0.0], [Vector3(.7, .10, -1.15), .30, 1.0]]:
		j.machoire = v[2]; var q: Vector3 = j.global_position + Basis(Vector3.UP, .3) * v[0] * e; q.y = maxf(q.y, jeu.haut(q.x, q.z) + .06 * e); c.near = .5; c.plan(q, q + Vector3.UP * .01, j.global_position + Vector3.UP * v[1] * e, 5.0, 50.0); for k in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw; var g := get_viewport().get_texture().get_image(); g.convert(Image.FORMAT_RGB8); g.resize(960, 540, Image.INTERPOLATE_LANCZOS); im.append(g)
	var pl := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	for i in im.size(): pl.blit_rect(im[i], Rect2i(0, 0, 960, 540), Vector2i(i % 2 * 960, i / 2 * 540))
	pl.save_png(a[1]); get_tree().quit()
