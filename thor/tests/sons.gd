extends Node3D
## Torture du mixage : des milliers de sons lancés, coupés, détruits. args : essai:sons <variante>
var v := ""; var n := 0; var K: Array = []; var ns := 0; var t0 := 0; var V: Array = []
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); v = a[1] if a.size() > 1 else "tout"; var c := Camera3D.new(); add_child(c); c.current = true; t0 = Time.get_ticks_msec()
	V = Son.durees.keys()
	for k in Son.info.keys(): if not k.begins_with("mus_") and not k.begins_with("amb_"): K.append(k)
func _process(_d: float) -> void:
	n += 1
	if v in ["tout", "3d"]: for k in 3: Son.jouer(K.pick_random(), Vector3(randf_range(-20, 20), 0, randf_range(-20, 20))); ns += 1
	if v in ["tout", "2d"]: for k in 2: Son.jouer(K.pick_random()); ns += 1
	if v in ["tout", "boucle"]:
		var h := Node3D.new(); add_child(h); Son.boucle("x%d" % n, "vol_boucle", h, 0.0); ns += 1; get_tree().create_timer(0.3).timeout.connect(h.queue_free)
		Son.boucle("y%d" % n, "vol_boucle"); get_tree().create_timer(0.2).timeout.connect(Son.arreter.bind("y%d" % n))
	if v in ["tout", "musique"] and n % 20 == 0: Son.musique(["mus_boss_1", "mus_boss_2", "mus_foret", ""].pick_random()); Son.voix(["v01", "h01", "m01"].pick_random())
	if v == "voix" and n % 3 == 0: Son.voix(V.pick_random()); ns += 1; if randf() < 0.3: Son.taire()
	if v == "filtre": Engine.time_scale = randf_range(0.1, 1.0); AudioServer.get_bus_effect(AudioServer.get_bus_index("Effets"), 1).cutoff_hz = randf_range(1100.0, 20000.0); Son.jouer(K.pick_random(), Vector3(randf_range(-9, 9), 0, 5)); ns += 1; if n % 3 == 0: Son.volumes()
	if n % 600 == 0: print("%s image %d, %d sons, %d s" % [v, n, ns, (Time.get_ticks_msec() - t0) / 1000])
	if Time.get_ticks_msec() - t0 > 48000: print("TENU ", v, " ", ns); get_tree().quit()
