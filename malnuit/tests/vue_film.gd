extends "res://tests/vue_jeu.gd"
func _ready():
	Etat.nouvelle(); Etat.en_cours = false; Etat.reglages["qualite"] = 1
	var M = load("res://scripts/main.gd"); M.lancer = "aucun"
	m = load("res://main.tscn").instantiate(); m.robot = true
	add_child(m)
	while m.etat != "attente": await get_tree().process_frame
	var f = load("res://scripts/film.gd").new(); f.monde = m; m.add_child(f)
	f.vitesse = 4.0
	f.seuls = Array(OS.get_cmdline_user_args().slice(2))
	var q := OS.get_cmdline_user_args()[1]
	var n := [0]
	f.signal_plan = func(nom):
		n[0] += 1
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/415583858575/scratchpad/j_%s_%02d_%s.png" % [q, n[0], nom]); print(nom)
	get_tree().create_timer(400).timeout.connect(func(): f._saute = true)
	if q == "prologue": await f.prologue()
	else:
		get_tree().create_timer(0.1).timeout.connect(func(): while true: await get_tree().process_frame; if m.menus.page == "carte": m.menus.suite.emit(); break)
		await f.fin(q)
	print("FILM OK"); get_tree().quit()
