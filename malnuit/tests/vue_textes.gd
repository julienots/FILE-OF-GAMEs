extends "res://tests/vue_jeu.gd"
## Quatre habitants parlent au même endroit pendant deux annonces : tout doit rester lisible. Puis l'écran des réglages.
func _ready():
	Etat.nouvelle(); Etat.en_cours = false
	var M = load("res://scripts/main.gd"); M.lancer = "aucun"
	m = load("res://main.tscn").instantiate(); m.robot = true; add_child(m)
	while m.etat != "attente": await get_tree().process_frame
	m.commencer("nuit")
	var ma: Maison = m.village.maisons[3]
	m.joueur.placer(ma.to_global(ma.V(-1.5, Maison.Y1, 1.0)), ma.rotation.y)
	for i in 10: await get_tree().process_frame
	m.fige = true
	var n := 0
	for h in m.habitants:
		if n >= 4: break
		h.set_process(false); h.etat = "regarde"; h.global_position = m.joueur.global_position - m.joueur.cam.global_basis.z * 2.0 + Vector3(n * 0.08, 0, 0); h.parole = ["AU SECOURS !", "Ne me touche pas !", "ELLE EST LÀ !", "Seigneur, protégez-nous."][n]; h._bt = 60.0; n += 1
	m.hud.mot("Dispersée", "Tu te rassembles dans la maison d'Élie."); m.hud.mot("Armand Delorme", "Il a brûlé les actes de tout le canton.")
	await photo("t1", 12); await photo("t2", 40)
	m.menus.reglages(func(): pass); await photo("t3", 6)
	get_tree().quit()
