extends Node
## Temps de script par sous-système, sans image : chrono <carte> x z
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var m: Node = load("res://main.tscn").instantiate(); add_child(m); Etat.place = -1; Etat.s = Etat.S0.duplicate(true); Etat.s.libre = true; Etat.s.formes = 6; Etat.s.etape = "libre"; Etat.r.dyn = false; Etat.r.qualite = 2
	var j: Jeu = m.jeu; await j.charger(a[1]); m.menu.charge = -1.0; var t := j.thor; t.global_position = Vector3(float(a[2]), j.monde.h(float(a[2]), float(a[3])), float(a[3])); j.cam.placer(); for k in 5: await get_tree().process_frame
	var F := {"monde.suivre": func(): j.monde.suivre(j.cam, 0.016), "monde._maj": func(): j.monde._maj(j.cam.global_position), "decor.suivre": func(): j.monde.decor.suivre(j.cam, 0.016), "decor.collisions": func(): j.monde.decor.collisions(t.global_position), "fx": func(): j.fx._process(0.016), "cape": func(): t.cape.simuler(0.016), "thor process": func(): t._process(0.016), "thor phys": func(): t._physics_process(0.016), "camera": func(): j.cam.suivre(0.016), "contexte": func(): j._contexte(), "camps": func(): j._camps_maj(), "jeu": func(): j._process(0.016), "corps.avancer": func(): t.corps.avancer(0.016)}
	for k in F:
		var t0 := Time.get_ticks_usec()
		for i in 30: F[k].call()
		print("%-18s %.2f ms" % [k, (Time.get_ticks_usec() - t0) / 30000.0])
	for x in 8: var e := j.creer(["draugr", "spectre"][x % 2], t.global_position + Vector3(cos(x), 0, sin(x)) * (4 + x), "", false)
	await get_tree().physics_frame; var t1 := Time.get_ticks_usec(); for i in 30: for e in j.ennemis: e._physics_process(0.016)
	print("8 ennemis phys       %.2f ms" % ((Time.get_ticks_usec() - t1) / 30000.0)); t1 = Time.get_ticks_usec(); for i in 30: for e in j.ennemis: if e.has_method("_process"): e._process(0.016)
	print("8 ennemis process    %.2f ms" % ((Time.get_ticks_usec() - t1) / 30000.0)); get_tree().quit()
