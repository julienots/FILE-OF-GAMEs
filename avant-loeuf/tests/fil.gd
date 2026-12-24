extends Node
## fil : étape 17 au doigt. Une tape ou un appui sur « Couper » éteint-il la lampe, de tous les côtés du poteau ?
func att(t: float) -> void: await get_tree().create_timer(t, true, false, true).timeout
func doigt(p: Vector2, bas: bool) -> void: var e := InputEventScreenTouch.new(); e.index = 3; e.position = p; e.pressed = bas; get_viewport().push_input(e, true)
func _ready() -> void:
	load("res://scripts/main.gd").rapide = true; var main = load("res://main.tscn").instantiate(); add_child(main)
	while main.jeu == null or not main.jeu.pret or main.etat != "titre": await get_tree().process_frame
	var jeu = main.jeu; var h = jeu.hud; var j = jeu.joueuse; var L: Array = load("res://scripts/recit_suite.gd").LAMPES; var rate := 0
	for duree: float in [.08, 1.3]:
		var ok := 0; main._choix("chapitre:17"); await att(1.0)
		while jeu.recit == null or not jeu.recit.tache.has("va"): await att(.1)
		for i in 3:
			for essai in 3:      # le fermier peut tirer entre-temps
				var a := i * 2.1 + essai; j.place(jeu.pose(L[i] + Vector3(cos(a), 0, sin(a)) * 1.0) + Vector3.UP * .05, a); await att(.35)
				jeu.fermier.place(jeu.pose(Vector3(-20, 0, 12)), 0.0); jeu.recit._vu = 0.0; var mot: String = h._boutons.action.texte; doigt(h._boutons.action.pos, true); await att(duree); doigt(h._boutons.action.pos, false); await att(.5)
				print("lampe %d essai %d, appui %.2f s, bouton « %s », objectif « %s »" % [i, essai, duree, mot, h._obj.text])
				if h._obj.text.contains("%d / 3" % (i + 1)) or (i == 2 and not h._obj.text.contains("/ 3")): ok += 1; break
		print(("ok   " if ok == 3 else "RATÉ ") + "%d lampes sur 3 avec un appui de %.2f s" % [ok, duree]); rate += int(ok < 3); main._choix("titre"); await att(1.0)
	get_tree().quit(rate)
