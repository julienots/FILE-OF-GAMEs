extends Node
## Images d'une partie jouée par un robot. vue sortie mode arene heros t1,t2,... [score_allie,score_adverse]
var a: PackedStringArray
var p: Partie
func _ready() -> void:
	Sauve.jetable = true
	Sauve.p.nom = "Julien"
	a = OS.get_cmdline_user_args()
	seed(int(a[6]) if a.size() > 6 else 5)
	var id := a[3]
	Sauve.p.choix = id
	Sauve.p.entraine = true
	if OS.has_environment("LEGER"): Sauve.p.reglages.qualite = 0
	var r := Menus.regle_rapide(id, a[1], a[2])
	if a[1] == "final":
		r = {"mode": "final", "arene": "chene", "objectif": 40, "duree": 300.0, "difficulte": 0.5, "equipes": [r.equipes[0]]}
	r.difficulte = 0.6
	if a.size() > 5 and a[5] != "-": r["avance"] = [int(a[5].split(",")[0]), int(a[5].split(",")[1])]
	if OS.has_environment("CAMP"): r["camp"] = int(OS.get_environment("CAMP"))
	p = Partie.new()
	add_child(p)
	p.demarrer(r)
	p.c.joueur.ia = IA.new(p.c.joueur, 0, 0.7)
	p.hud.set_script(p.hud.get_script())
	p.terminee.connect(func(_x): print("terminee ", _x.score))
	var t := 0.0
	var k := 0
	var ts := a[4].split(",")
	Engine.time_scale = 1.0
	while k < ts.size():
		await get_tree().process_frame
		# avance simulée : l'image est lente ici, le temps de jeu ne doit pas l'être
		var v := float(ts[k])
		if p._etape == "presente" and v > 4.0: p._passe = true
		if p._etape == "compte" and v > 4.0: p._go(); p.hud.compte = ""
		if v - t > 0.6 and p._etape == "jeu":
			while v - t > 0.4 and p.c.phase == "jeu":
				p.c.avancer(1.0 / 30.0)
				t += 1.0 / 30.0
			p.c.fx.nombres.clear()
			for n in p.c.fx._sols.duplicate(): n.t = 9.0
			p.c.fx.cible_cam = p.c.joueur.pos
			p.hud.annonces.clear()
			continue
		t += get_process_delta_time()
		if t >= v:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s_%s.jpg" % [a[0], ts[k]], 0.9)
			k += 1
	print("tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " appels ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()
