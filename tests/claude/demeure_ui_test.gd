extends SceneTree
## « Ce qui demeure » : parcours complet de l'interface sans écran.
## Chargement → titre → fondation → plantation (vrai toucher sur la carte) → genèse → vie →
## chaque panneau → actes du Fondateur → bouture → Ravaudeur → fermeture et retour
## (rattrapage des mois écoulés, récapitulatif d'absence).
const App = preload("res://demeure/app.gd")
const Bouture = preload("res://demeure/sim/bouture.gd")
const World = preload("res://demeure/sim/world.gd")

var checks := 0
var failures := 0
var app

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("ÉCHEC : ", what)
	else:
		print("ok : ", what)

func _init() -> void:
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func find(node: Node, name: String) -> Node:
	if node.name == name:
		return node
	for c in node.get_children():
		var r := find(c, name)
		if r:
			return r
	return null

func press(name: String) -> bool:
	var b := find(app.root, name)
	if b == null or not (b is Button) or b.disabled:
		return false
	b.pressed.emit()
	await frames(3)
	return true

func touch(pos: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = pos
		e.pressed = pressed
		root.push_input(e)
		await process_frame
	await frames(2)

func world_to_screen(p: Vector2) -> Vector2:
	# push_input attend des coordonnées de fenêtre : on applique l'étirement de la fenêtre
	return root.get_final_transform() * (root.get_canvas_transform() * p)

func boot() -> void:
	app = App.new()
	app.store.dir = "user://demeure_test_ui"
	root.add_child(app)
	for s in app.build_steps():
		while not s[1].call():
			await process_frame
		await process_frame
	app.begin()
	await frames(5)

func _run() -> void:
	var probe = App.new()
	probe.store.dir = "user://demeure_test_ui"
	probe.store.wipe()
	probe.free()
	DirAccess.remove_absolute("user://demeure/options.cfg")
	await boot()
	check(app.state == "title" and app.modal != null, "premier lancement : écran titre")
	check(await press("Fonder"), "bouton Fonder un monde")
	check(app.state == "setup", "fenêtre de fondation")
	var name_edit: LineEdit = find(app.root, "Nom")
	name_edit.text = "Monde d'essai"
	check(await press("Planter"), "bouton Planter la graine")
	check(app.state == "plant" and app.modal == null, "en attente du toucher de plantation")
	# toucher la mer : refusé ; toucher une prairie : accepté
	var w = app.world
	var sea := Vector2i(-1, -1)
	var land := Vector2i(-1, -1)
	for y in range(8, w.H - 8):
		for x in range(8, w.W - 8):
			if sea.x < 0 and w.biome[w.idx(x, y)] == 1:
				sea = Vector2i(x, y)
			if land.x < 0 and w.land_biome(w.idx(x, y)) == 3 and w.site_score(x, y, 10) > 22:
				land = Vector2i(x, y)
	app.map.focus(sea, 1.0)
	app.map.cam.position = (Vector2(sea) + Vector2(0.5, 0.5)) * 20.0
	await frames(3)
	await touch(world_to_screen((Vector2(sea) + Vector2(0.5, 0.5)) * 20.0))
	check(not w.planted and app.toast.visible, "la graine ne prend pas dans la mer (message affiché)")
	app.map.cam.position = (Vector2(land) + Vector2(0.5, 0.5)) * 20.0
	await frames(3)
	await touch(world_to_screen((Vector2(land) + Vector2(0.5, 0.5)) * 20.0))
	check(w.planted, "un vrai toucher plante la graine")
	check(app.state == "genesis", "la genèse commence")
	await frames(90)
	check(w.month > 0, "la genèse fait passer les mois (%d)" % w.month)
	check(app.banner_btn.visible, "bouton Passer visible")
	app.banner_btn.pressed.emit()
	await frames(4)
	check(app.state == "live" and w.month >= 120, "genèse terminée : dix ans (%d mois)" % w.month)
	check(w.world_name == "Monde d'essai", "le nom choisi est gardé")
	check(app.modal != null, "message « Le monde est planté »")
	app._close_modal()
	await frames(2)
	check(app.store.has_save(), "le monde est sauvegardé dès la fin de la genèse")
	# panneaux
	for tab in ["chronique", "peuples", "agents", "agir", "boutures", "options"]:
		check(await press("tab_" + tab), "onglet %s" % tab)
		check(app.panel.visible and app.panel_body.get_child_count() > 0, "panneau %s rempli" % tab)
	app._open_panel("chronique")
	await frames(2)
	app.tab = "legendes"
	app._fill_panel()
	await frames(2)
	check(app.panel_body.get_child_count() >= 2, "légendes affichées")
	app._close_panel()
	# toucher une ville → fiche
	var t: Dictionary = w.alive_towns()[0]
	app.map.cam.position = app.map._tp(t)
	await frames(3)
	await touch(world_to_screen(app.map._tp(t)))
	check(app.card.visible and app.map.selected == int(t["id"]), "toucher une ville ouvre sa fiche")
	# acte : bénir par le panneau Agir puis un toucher
	w.founder["essence"] = 5
	app._open_panel("agir")
	await frames(2)
	check(await press("act_benir"), "action Bénir une terre")
	check(app.map.placing == "benir" and app.banner.visible, "bandeau de placement")
	await touch(world_to_screen(app.map._tp(t)))
	check(w.blessings.size() == 1 and int(w.founder["essence"]) == 4, "la terre est bénie, une goutte dépensée")
	check(app.map.placing == "", "fin du placement")
	app._open_panel("agir")
	await frames(2)
	check(await press("act_songe"), "action Envoyer un songe")
	await touch(world_to_screen(app.map._tp(t)))
	check(int(w.founder["essence"]) == 3, "songe envoyé à la ville touchée")
	# bouture d'un autre monde
	var other := World.new()
	other.generate(4242, "Monde voisin")
	for i in other.W * other.H:
		if other.can_settle(i % other.W, i / other.W) and other.land_biome(i) == 3:
			other.plant(i % other.W, i / other.W)
			break
	for i in 200:
		other.tick()
	var code: String = Bouture.make(other)
	app._open_panel("boutures")
	await frames(2)
	var inp: TextEdit = find(app.root, "BoutureIn")
	inp.text = code
	var cultures_before: int = w.alive_cultures().size()
	check(await press("Accueillir"), "bouton Accueillir")
	check(w.alive_cultures().size() == cultures_before + 1, "la bouture a accosté")
	# Ravaudeur à la demande
	app._open_panel("options")
	await frames(2)
	check(await press("Ravaudeur"), "appeler le Ravaudeur")
	app._close_panel()
	# fermeture : on recule l'horodatage pour simuler 30 mois d'absence
	app._save()
	var month_saved: int = w.month
	var data: Dictionary = app.store.load_latest()
	data["clock"]["last_real"] = float(data["clock"]["last_real"]) - 900.0 * 30.0 - 1.0
	app.store.save(data)
	app.queue_free()
	await frames(3)
	await boot()
	check(app.state == "live", "au retour, le monde est vivant sans repasser par le titre")
	check(app.world.month == month_saved + 30, "les 30 mois d'absence ont été rattrapés (%d → %d)" % [month_saved, app.world.month])
	check(app.modal != null and find(app.root, "Retrouver") != null, "récapitulatif « Pendant ton absence »")
	check(await press("Retrouver"), "fermer le récapitulatif")
	check(app.world.world_name == "Monde d'essai", "nom retrouvé")
	# retour Android : ferme la fiche puis le panneau sans quitter
	app._open_panel("peuples")
	await frames(2)
	app._back()
	check(not app.panel.visible, "retour Android ferme le panneau")
	# fin de siècle : l'Âge sans Fondateur et son message
	while app.world.month < 1199:
		app.world.tick()
	app.clock.residual = 900.0
	app._live_clock()
	await frames(3)
	check(app.world.age_over() and app.cerne_seen and app.modal != null, "le Grand Cerne est annoncé")
	app._close_modal()
	app._open_panel("agir")
	await frames(2)
	check(find(app.root, "act_benir") == null, "après cent ans, plus d'actions")
	app.store.wipe()
	print("demeure_ui : %d vérifications, %d échecs" % [checks, failures])
	quit(0 if failures == 0 else 1)
