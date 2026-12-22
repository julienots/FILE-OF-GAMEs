extends "res://tests/vue_jeu.gd"
## Qui pèse quoi : on cache un groupe à la fois.
func n(t: String) -> void:
	for i in 3: await get_tree().process_frame
	print("%-22s appels %4d  tri %7d" % [t, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
func _ready():
	Etat.nouvelle(); Etat.en_cours = false; Etat.reglages["qualite"] = int(OS.get_cmdline_user_args()[1])
	var M = load("res://scripts/main.gd"); M.lancer = "aucun"
	m = load("res://main.tscn").instantiate(); m.robot = true
	add_child(m)
	while m.etat != "attente": await get_tree().process_frame
	m.commencer("nuit")
	for lieu in ["maison", "rue"]:
		if lieu == "maison":
			var b: Maison = m.village.maison("boulanger")
			mettre("honore", 0, true); pres(b, -0.4, 0, -1.8, b.to_global(b.V(-2.2, 0, 0.6)))
		else: m.joueur.placer(Vector3(12, 0, Village.zr(12)), PI / 2)
		for i in 4: await get_tree().process_frame
		await n(lieu)
		m.fige = true
		for h in m.habitants: h.visible = false
		await n("sans gens"); for h in m.habitants: h.visible = true
		m.village.soleil.shadow_enabled = false; await n("sans ombre lune"); m.village.soleil.shadow_enabled = int(OS.get_cmdline_user_args()[1]) > 0
		m.village.set_process(false)
		for l in m.find_children("*", "OmniLight3D", true, false): l.shadow_enabled = false
		await n("sans ombre lampes"); m.village.set_process(true)
		for t in ["MultiMeshInstance3D"]:
			var l = m.village.find_children("*", t, true, false); for x in l: x.visible = false
			await n("sans vegetation"); for x in l: x.visible = true
		for x in m.village.maisons: x.dedans.visible = false; 
		m.village.set_process(false); await n("sans interieurs"); m.village.set_process(true)
		m.fige = false
	get_tree().quit()
