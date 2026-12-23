extends Node
## premier : vrai premier lancement (intro complète, chargement, titre, nouvelle vie), en touchant l'écran toutes les secondes.
func _ready() -> void:
	var main = load("res://main.tscn").instantiate(); add_child(main); var e := ""; var t0 := Time.get_ticks_msec(); var k := 0.0
	while (Time.get_ticks_msec() - t0) < 48000:
		await get_tree().process_frame; k -= get_process_delta_time()
		if str(main.etat) != e: e = str(main.etat); print("%.1f s : %s" % [(Time.get_ticks_msec() - t0) / 1000.0, e])
		if e == "titre" and main.menus.page == "titre": k = 30.0; await get_tree().create_timer(1.0).timeout; print("nouvelle vie"); main._choix("nouvelle")
		if k < 0.0: k = 1.0; var ev := InputEventScreenTouch.new(); ev.pressed = true; ev.position = Vector2(900, 360); get_viewport().push_input(ev, true); var ev2 := ev.duplicate(); ev2.pressed = false; get_viewport().push_input(ev2, true)
	print("fin : étape ", Etat.partie["etape"], ", état ", main.etat); get_tree().quit()
