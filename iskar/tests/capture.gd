extends Node
## Captures du vrai jeu. godot tests/capture.tscn -- sortie mode n pas(s)   modes : titre film evasion monde heros:nom final
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var mode: String = a[1]; var n := int(a[2]); var pas := float(a[3]); Etat.sauver_actif = false; Etat.nouveau(); Etat.opt["qualite"] = int(OS.get_environment("Q")) if OS.has_environment("Q") else 1; var j: Jeu = load("res://main.tscn").instantiate(); get_tree().root.add_child.call_deferred(j); await get_tree().create_timer(0.5).timeout; j.fige_qualite = true
	match mode.get_slice(":", 0):
		"titre": pass
		"reglages": j.hud.reglages()
		"carte": Etat.etape = 2; j.jouer(false); await get_tree().create_timer(2).timeout; j.hud.grande_carte()
		"film": j.jouer(true)
		"evasion": Etat.etape = 1; Etat.sauver_actif = false; j.jouer(false)
		"monde": Etat.etape = 2; Etat.gagner(int(mode.get_slice(":", 1)) if ":" in mode else 0); j.jouer(false)
		"heros": Etat.etape = 2; Etat.gagner(3000); j.jouer(false); await get_tree().create_timer(2).timeout; j._duel(j._partie, mode.get_slice(":", 1))
		"chute", "fin", "mine":
			Etat.etape = 2; Etat.gagner(9000); j.jouer(false); await get_tree().create_timer(2).timeout; j._partie += 1
			if mode == "mine": j.vider(); j.film.debut()
			j.film.call({"chute": "chute", "fin": "fin", "mine": "_fin_intro"}[mode])
		"final": Etat.etape = 3; Etat.regions = Monde.REGIONS.keys(); Etat.heros = Jeu.ZEN.duplicate(); Etat.gagner(12000); j.jouer(false)
	if a.size() > 4: await get_tree().create_timer(float(a[4])).timeout
	if a.size() > 5: var f := FileAccess.open(a[5], FileAccess.READ).get_as_text(); var g := GDScript.new(); g.source_code = f; g.reload(); var o = g.new(); add_child(o); o.go(j)
	for k in n: await get_tree().create_timer(pas).timeout; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [a[0], k])
	print("images/s ", Engine.get_frames_per_second(), " tri ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " appels ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)); get_tree().quit()
