extends Node
## poids_suite <étape> [qualité] : triangles, appels de dessin et mémoire vidéo dans les mondes de la suite, sur 4 caps.
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); load("res://scripts/main.gd").rapide = true; var main = load("res://main.tscn").instantiate(); add_child(main)
	while main.jeu == null or not main.jeu.pret or main.etat != "titre": await get_tree().process_frame
	var jeu = main.jeu; jeu.robot = true; if a.size() > 2: Etat.reglages["qualite"] = int(a[2]); jeu.qualite = int(a[2])
	Etat.nouvelle(); Etat.partie["etape"] = int(a[1]); Etat.partie["chapitre"] = 8; Etat.sauve(); main._choix("continue")
	while jeu.chantier == null: await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout; var t := 0.0; var n := 0; var pt := 0.0; var pn := 0.0; var v := get_viewport().get_viewport_rid(); var l0: float = jeu.vue.lacet
	for k in 4:
		jeu.vue.lacet = l0 + k * TAU / 4.0; for i in 2: await RenderingServer.frame_post_draw
		var x := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME); var y := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME); t += x; n += y; pt = maxf(pt, x); pn = maxf(pn, y)
	print("  ici %s, taille %.1f m, étape %d, caméra %s, minimum %.0f" % [jeu.ici, jeu.joueuse.ech * .45, int(Etat.partie["etape"]), jeu.vue.global_position, pn]); if OS.has_environment("IMG"): get_viewport().get_texture().get_image().save_png(OS.get_environment("IMG"))
	print("étape %s : %d 000 triangles (pire %d 000), %d appels (pire %d), %d Mo vidéo" % [a[1], t / 4000, pt / 1000, n / 4, pn, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576]); get_tree().quit()
