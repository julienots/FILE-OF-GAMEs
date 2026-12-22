extends "res://tests/vue_jeu.gd"
## Les salles et les chambres des huit maisons, vues par la caméra du jeu.
func _ready():
	Etat.nouvelle(); Etat.en_cours = false
	var M = load("res://scripts/main.gd"); M.lancer = "aucun"
	m = load("res://main.tscn").instantiate(); m.robot = true; add_child(m)
	while m.etat != "attente": await get_tree().process_frame
	m.commencer("nuit"); m.hud.visible = false; m.hud.fondu = 0.0
	var de := int(OS.get_cmdline_user_args()[1])
	for i in range(de, de + 2):
		var ma = m.village.maisons[i] if i < 7 else m.village.repaire
		if i < 7 and ma == m.village.repaire: ma = m.village.maisons[7]
		for p in [4, 5]:
			var ch = ma.pieces[p % 4]
			var c = ma.to_global(ma.V((ch["x0"] + ch["x1"]) / 2, 0.0 if p % 4 < 2 else Maison.Y1, 1.0))
			m.joueur.placer(c + (ma.global_basis.z * 1.6 if p > 3 else Vector3.ZERO), ma.rotation.y + (0.5 if p > 3 else 0.0)); m.joueur.tangage = -0.22
			for k in 12: await get_tree().process_frame
			await photo("m%d_%d" % [i, p], 1)
	get_tree().quit()
