extends Node
## vue_jeu <png> <plan,plan…> : plans fixes du jeu réel, sans attendre l'histoire. Plan = nom:x,z,cap,heure[,recul]
const PLANS := {"titre": [], "cour": [0, 8, 0, 11], "nuit": [2, 7, .6, 22.5], "nid": [-.6, -.9, .4, 9, .9], "perchoir": [.6, .6, 0, 20.5, 1.2], "dessous": [0, 1.2, 0, 10], "dessous_nuit": [.35, .3, 0, 1.5], "soir": [-6, 4, -1.2, 19.4], "foret": [-12, -84, 0, 17], "ble": [-34, -9, 1.5, 19], "etang": [-50, 84, 3, 8], "aube": [6, 7, .8, 6.4], "ferme": [18, 6, -1.0, 10], "grange": [20, -29, 0, 15]}
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var noms := a[2].split(","); var im: Array = []
	load("res://scripts/main.gd").rapide = true; var main = load("res://main.tscn").instantiate(); add_child(main)
	while main.jeu == null or not main.jeu.pret or main.etat != "titre": await get_tree().process_frame
	var jeu = main.jeu
	for n in noms:
		if n != "titre":
			var p: Array = PLANS[n]
			if main.menus.page != "": main.menus.ferme()
			jeu.hud.visible = false; jeu.heure = p[3]; var j = jeu.joueuse; j.visible = true; if j.age != "poule": j.devient("poule")
			var c := Vector3(p[0], 0, p[1]); var dedans: bool = absf(c.x) < 3 and absf(c.z) < 2 and not n.begins_with("dessous"); var y: float = jeu.hauteur_sol(c + Vector3.UP * (.95 if dedans else .0), .35 if absf(c.x) < 3 and absf(c.z) < 2 else 1.3); j.place(Vector3(c.x, y + .03, c.z), p[2]); jeu.vue.film = false; jeu.vue.recul = p[4] if p.size() > 4 else 1.25; jeu.vue.derriere(p[2]); jeu.vue.rend()
			for i in 5: if not n.begins_with("dessous") and not dedans: jeu.montre(jeu.poules[i], jeu.pose(c + Vector3(-1.4 + i * .8, 0, -1.6 - .5 * (i % 2)).rotated(Vector3.UP, p[2])), i * 1.4)
			jeu.set_process(false)
		for i in 7: await get_tree().process_frame
		await RenderingServer.frame_post_draw; var g := get_viewport().get_texture().get_image(); g.convert(Image.FORMAT_RGB8); g.resize(960, 540, Image.INTERPOLATE_LANCZOS); im.append(g); print("vu ", n)
	var pl := Image.create(1920, 540 * ceili(im.size() / 2.0), false, Image.FORMAT_RGB8)
	for i in im.size(): pl.blit_rect(im[i], Rect2i(0, 0, 960, 540), Vector2i(i % 2 * 960, i / 2 * 540))
	pl.save_png(a[1]); get_tree().quit()
