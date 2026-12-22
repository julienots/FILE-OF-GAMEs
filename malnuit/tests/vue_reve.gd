extends "res://tests/vue_jeu.gd"
func _ready():
	Etat.nouvelle(); Etat.en_cours = false; Etat.reglages["qualite"] = 1
	var M = load("res://scripts/main.gd"); M.lancer = "aucun"
	m = load("res://main.tscn").instantiate(); m.robot = true
	add_child(m)
	while m.etat != "attente": await get_tree().process_frame
	m.commencer("nuit"); m.hud.fondu = 0.0; Etat.noeuds = ["a","b","c","d","e","f"]
	var fait := {}
	var mien: Array = Array(OS.get_cmdline_user_args().slice(1))
	for q in m.habitants:
		var t: String = q.d["reve"]
		if fait.has(t) or not t in mien: continue
		fait[t] = true
		q._au_lit()
		await m.entrer_reve(q)
		m.hud._mots.clear(); m.hud.fondu = 0
		var r = m.reve
		r.joueur.global_position = Vector3(0, r.sol(0, 11), 11); r.vie = 1.0
		r.veilleuse.global_position = Vector3(-5, 0, 1)
		await photo("r_" + t, 9)
		if t in ["pain", "rose", "champ"]:
			while not r.lueurs.is_empty(): r.joueur.global_position = r.lueurs[0].global_position; r.agir()
			r.veilleuse.global_position = Vector3(9, 0, -9); r.vie = 1.0
			r.joueur.global_position = Vector3(0, 0, 6.5); r.tangage = 0.12
			await photo("r_%s2" % t, 9)
			r.joueur.global_position = Vector3(0, 0, 2.5); r.agir()
			for i in 200:
				await get_tree().process_frame
				if r._final > (2.0 if t == "rose" else 0.9): break
			await photo("r_%s3" % t, 1)
		r.finir(true)
		while m.etat != "jeu": await get_tree().process_frame
	get_tree().quit()
