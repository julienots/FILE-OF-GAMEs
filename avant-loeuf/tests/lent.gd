extends Node
## lent : les gestes comptent-ils à basse fluidité ? On impose 60, 20, 10, 6 et 3 images par seconde.
func _ready() -> void:
	load("res://scripts/main.gd").rapide = true; var main = load("res://main.tscn").instantiate(); add_child(main)
	while main.jeu == null or not main.jeu.pret or main.etat != "titre": await get_tree().process_frame
	var jeu = main.jeu; Etat.nouvelle(); Etat.partie["etape"] = 16; Etat.partie["chapitre"] = 5; main._choix("continue"); var j = jeu.joueuse
	while jeu.recit == null or not jeu.recit.libre: await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout; var n := {"picore": 0, "gratte": 0}; j.picore.connect(func(_p): n.picore += 1); j.gratte.connect(func(_p): n.gratte += 1); var rate := 0
	for ips in [60, 20, 10, 6, 3]:
		Engine.max_fps = ips
		for g in ["picore", "gratte"]:
			var avant: int = n[g]; for i in 3:
				j.lache(); await get_tree().process_frame; j.fait(g, .5 if g == "picore" else 1.05); while j.geste == g: await get_tree().process_frame
			var ok: bool = n[g] - avant >= 3; rate += 0 if ok else 1; print("%s %2d images/s  %s : %d coups pour 3 gestes" % ["ok  " if ok else "RATÉ", ips, g, n[g] - avant])
	print("%d ratés" % rate); get_tree().quit(rate)
