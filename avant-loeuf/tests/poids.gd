extends Node
## poids [qualité...] : triangles, appels de dessin et mémoire vidéo dans les lieux clés.
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var qs := a.slice(1) if a.size() > 1 else PackedStringArray(["1", "2"])
	var jeu = load("res://scripts/jeu.gd").new(); add_child(jeu); jeu.construit()
	while not jeu.pret: await get_tree().process_frame
	jeu.heure = 11.0; for i in jeu.poules.size(): jeu.montre(jeu.poules[i], jeu.pose(Vector3(-3 + i * 1.3, 0, 6)), 0.0)
	print("prêt en %.1f s" % (Time.get_ticks_msec() / 1000.0)); jeu.joueuse.devient("poule")
	var j = jeu.joueuse
	for q in qs:
		jeu.qualite = int(q); jeu._applique()
		for l in [["cour", Vector3(0, 0, 8), 0.0], ["cour vers ferme", Vector3(-6, 0, 4), -1.6], ["pré vers forêt", Vector3(-5, 0, -30), 0.0], ["forêt", Vector3(-12, 0, -95), 0.5], ["blé", Vector3(-40, 0, -8), 1.5], ["étang", Vector3(-50, 0, 85), 3.0]]:
			j.place(jeu.au_sol(l[1]) + Vector3.UP * .05, l[2]); jeu.vue.derriere(l[2]); jeu.vue.rend(); for i in 5: await get_tree().process_frame
			await RenderingServer.frame_post_draw; var t := Time.get_ticks_usec(); await RenderingServer.frame_post_draw
			print("q%s %-16s %7d triangles %4d appels %4d objets  %4d ms ici  vidéo %d Mo" % [q, l[0], Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), (Time.get_ticks_usec() - t) / 1000, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576])
	# Qui pèse quoi, dans la cour, à la dernière qualité demandée.
	j.place(jeu.au_sol(Vector3(0, 0, 8)) + Vector3.UP * .05, 0.0); jeu.vue.derriere(0.0); jeu.vue.rend()
	var parts := {"tout": [], "herbes": [jeu.monde.semis], "arbres": [jeu.monde.arbres], "bâti": [jeu.monde.bati], "sol": [jeu.monde.terrain], "poules": jeu.poules, "joueuse": [j]}
	var tout := 0
	for n in parts:
		for x in parts[n]: if x: x.visible = false
		for i in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw; var v := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if n == "tout": tout = v
		print("poids %-8s %7d" % [n, v if n == "tout" else tout - v])
		for x in parts[n]: if x: x.visible = true
	get_tree().quit()
