extends Node
## cout_marche [étape] : coût d'un pas de physique de la poule en ville, sol / immeubles / voitures coupés tour à tour.
var jeu: Node3D
func _ready() -> void:
	load("res://scripts/main.gd").rapide = true; var main = load("res://main.tscn").instantiate(); add_child(main)
	while main.jeu == null or not main.jeu.pret or main.etat != "titre": await get_tree().process_frame
	jeu = main.jeu; jeu.robot = true; Etat.nouvelle(); Etat.partie["etape"] = int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else 23; Etat.partie["chapitre"] = 8; Etat.sauve(); main._choix("continue")
	while jeu.chantier == null: await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout; var j = jeu.joueuse; j.set_physics_process(false); var sol: Node = jeu.ville.get_node("Sol")
	print("ech %.1f ; formes du sol %d ; triangles %d" % [j.ech, sol.get_child_count(), sol.get_children().reduce(func(a, c): return a + (c.shape.get_faces().size() / 3 if c.shape is ConcavePolygonShape3D else 0), 0)])
	for v in ["tout", "sans sol", "sans immeubles", "sans voitures"]:
		var l: Array = {"sans sol": [sol], "sans immeubles": jeu.ville.find_child("Bati", false, false).corps if jeu.ville.find_child("Bati", false, false) else [], "sans voitures": jeu.ville.trafic._corps}.get(v, [])
		for c in l: if is_instance_valid(c): c.collision_layer = 0
		await get_tree().physics_frame; await get_tree().physics_frame; var p0: Vector3 = j.global_position; var t := 0; var pire := 0
		for k in 240:
			if k % 30 == 0: await get_tree().physics_frame
			j.commande = Vector2(.3, 1.0); j.course = true; var a := Time.get_ticks_usec(); j._physics_process(1.0 / 60.0); var d := Time.get_ticks_usec() - a; t += d; pire = maxi(pire, d)
		print("%-16s %.2f ms par pas (pire %.2f), avancée %.1f m" % [v, t / 240000.0, pire / 1000.0, p0.distance_to(j.global_position)]); j.global_position = p0
		for c in l: if is_instance_valid(c): c.collision_layer = 1
	get_tree().quit()
