extends Node
## Deux jours et deux nuits simulés vite : chacun vit sa vie, personne ne se perd ni ne reste coincé.
var M
var echecs := 0
func verif(ok: bool, t: String): 
	if not ok: echecs += 1; print("ECHEC ", t)
func _ready():
	Etat.nouvelle(); Etat.en_cours = false
	M = load("res://scripts/main.gd"); M.lancer = "aucun"
	var m = load("res://main.tscn").instantiate(); m.robot = true
	add_child(m)
	while m.etat != "attente": await get_tree().process_frame
	Engine.time_scale = 12.0; Engine.max_fps = 0
	m.commencer("nuit")
	var bouge := {}; var etats := {}; var dehors := 0; var cycles := 0; var pire := {}
	var der := "nuit"
	var t0 := Time.get_ticks_msec()
	while cycles < 4 and Time.get_ticks_msec() - t0 < 80000:
		await get_tree().process_frame
		if m.phase != der: 
			cycles += 1; der = m.phase; print("phase ", der, " jour ", Etat.jour, " ms ", Time.get_ticks_msec() - t0)
			for h in m.habitants: if m.phase == "jour": print("   ", h.id, " ", etats.get(h.id, {}).keys()); etats[h.id] = {}
		m.joueur.global_position = Vector3(48, 0, 8)
		for h in m.habitants:
			etats[h.id] = etats.get(h.id, {}); etats[h.id][h.etat] = true
			if not bouge.has(h.id) or bouge[h.id][0].distance_to(h.global_position) > 0.3 or h.dort(): bouge[h.id] = [h.global_position, m.temps, m.phase]
			elif bouge[h.id][2] == m.phase: pire[h.id] = maxf(pire.get(h.id, 0), m.temps - bouge[h.id][1])
			else: bouge[h.id][1] = m.temps; bouge[h.id][2] = m.phase
			if h.global_position.y < -0.2 or h.global_position.y > 3.9: verif(false, "%s hors sol %s %s" % [h.id, h.global_position, h.etat]); h.global_position.y = 0
	verif(cycles == 4, "cycles %d" % cycles)
	for k in pire: verif(pire[k] < 75, "%s immobile %.0f s" % [k, pire[k]])
	print("RESULTAT ", "OK" if echecs == 0 else "%d echecs" % echecs, " images ", Engine.get_frames_drawn())
	get_tree().quit()
