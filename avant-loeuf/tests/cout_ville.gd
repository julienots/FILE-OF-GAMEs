extends Node
## cout_ville : temps de calcul (ms par image, sans rendu) en ville, en coupant une part après l'autre.
func _ready() -> void:
	load("res://scripts/main.gd").rapide = true; var main = load("res://main.tscn").instantiate(); add_child(main)
	while main.jeu == null or not main.jeu.pret or main.etat != "titre": await get_tree().process_frame
	var jeu = main.jeu; jeu.robot = true; Etat.nouvelle(); Etat.partie["etape"] = int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else 23; Etat.partie["chapitre"] = 8; Etat.sauve(); main._choix("continue")
	while jeu.chantier == null: await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout; Engine.max_fps = 30
	await mesure("tout"); var l: Array = []
	for n in jeu.ville.get_children(): if n.is_processing() or n.is_physics_processing(): l.append(n)
	for n in l + [jeu.ville, jeu.joueuse, jeu.chantier, jeu.vue, jeu.hud, jeu.ciel]:
		var a: int = n.process_mode; n.process_mode = Node.PROCESS_MODE_DISABLED; await mesure("sans %s (%s)" % [n.name, n.get_script().resource_path.get_file() if n.get_script() else n.get_class()]); n.process_mode = a
	get_tree().quit()
func mesure(t: String) -> void:
	for k in 3: await get_tree().process_frame
	var p := 0.0; var f := 0.0; var m := 0.0; var n := 45
	for k in n: await get_tree().process_frame; var x := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0; p += x; m = maxf(m, x); f += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	print("%-34s image %.2f ms (pire %.1f)  physique %.2f ms" % [t, p / n, m, f / n])
