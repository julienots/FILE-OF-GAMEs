extends Node
## Images de la leçon (étapes) et de la fin de partie. vue_fin sortie lecon|victoire|defaite|final
func photo(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(n, 0.9)
func att(t: float) -> void: await get_tree().create_timer(t).timeout
func _ready() -> void:
	Sauve.jetable = true
	Sauve.p = Sauve.neuf()
	Sauve.p.nom = "Julien"
	var a := OS.get_cmdline_user_args()
	var r := Menus.regle_rapide("braise", "floraison", "clairiere")
	if a[1] == "lecon": r = Menus.regle_lecon()
	if a[1] == "final": r = {"mode": "final", "arene": "chene", "objectif": 40, "duree": 300.0, "difficulte": 0.5, "equipes": [r.equipes[0]]}
	var p := Partie.new()
	add_child(p)
	p.demarrer(r)
	while p._etape != "jeu":
		p._passe = true
		if p._etape == "compte": p._go()
		await get_tree().process_frame
	match a[1]:
		"victoire": p.c._score(0, 48); p.c._score(1, 30)
		"defaite": p.c._score(1, 50); p.c._score(0, 30)
	if a[1] == "final": p.c.verse = 38
	if a[1] != "lecon": p.c.joueur.ia = IA.new(p.c.joueur, 0, 0.7)
	await att(0.6)
	match a[1]:
		"victoire": p.c._score(0, 7)
		"defaite": p.c._score(1, 5)
		"final": p.c.termine(0)
	for k in 4:
		if a[1] == "lecon" and k: p.lecon._suite()
		await att(1.2)
		await photo("%s_%d.jpg" % [a[0], k])
	get_tree().quit()
