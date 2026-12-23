extends Node
## coince [x0 z0 x1 z1 pas] : lâche la poule partout dans une zone, la fait courir dans 8 directions, et signale les endroits d'où elle ne sort pas.
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var x0 := float(a[1]); var z0 := float(a[2]); var x1 := float(a[3]); var z1 := float(a[4]); var pas := float(a[5])
	load("res://scripts/main.gd").rapide = true; var main = load("res://main.tscn").instantiate(); add_child(main)
	while main.jeu == null or not main.jeu.pret or main.etat != "titre": await get_tree().process_frame
	var jeu = main.jeu; Etat.nouvelle(); Etat.partie["etape"] = 16; Etat.partie["chapitre"] = 5; main._choix("continue"); var j = jeu.joueuse
	while jeu.recit == null or not jeu.recit.libre: await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout; for r in jeu.renards.duplicate(): r.dirige = true; r.stop()
	jeu.coule = false; Engine.time_scale = 12.0; Engine.physics_ticks_per_second = 360; Engine.max_physics_steps_per_frame = 60; Engine.max_fps = 0
	var n := 0; var mal := 0; var t0 := Time.get_ticks_msec(); var x := x0
	while x <= x1:
		var z := z0
		while z <= z1:
			if Time.get_ticks_msec() - t0 > 42000: print("temps écoulé à x=%.1f" % x); x = 1e9; break
			var h: float = jeu.hauteur_sol(Vector3(x, 0, z), 5.0); j.place(Vector3(x, h + .15, z), 0.0); await get_tree().create_timer(.3).timeout
			var o: Vector3 = j.global_position; var loin := 0.0; n += 1
			for k in 8:
				var d := Vector2.UP.rotated(k * TAU / 8); var t := 0.0
				while t < 2.2 and loin < 1.6: t += get_process_delta_time(); j.commande = d; j.course = true; j.saut = fmod(t, .8) < .4; await get_tree().process_frame; loin = maxf(loin, Vector2(j.global_position.x - o.x, j.global_position.z - o.z).length())
				if loin >= 1.6: break
			j.commande = Vector2.ZERO; j.saut = false
			if loin < 1.6: mal += 1; print("COINCÉE en (%.2f, %.2f, %.2f), sort de %.2f m" % [o.x, o.y, o.z, loin])
			z += pas
		x += pas
	print("%d points, %d pièges" % [n, mal]); get_tree().quit()
