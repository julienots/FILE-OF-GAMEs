extends SceneTree
## Sauvegarde dans le vrai jeu : en pleine traversée, fichier corrompu, reprise de l'état du monde
## (bâche, aides, garde de Bernard), décision de fin, réglages.
const Game = preload("res://ciel/game.gd")
const Passage = preload("res://ciel/rules/passage.gd")
const DIR := "user://ciel_test_save"
var fails := 0
var passes := 0

func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
		print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _init() -> void:
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func make_game() -> Node:
	var g = Game.new()
	g.saves.dir = DIR
	g.settings.path = DIR + "/settings.cfg"
	root.add_child(g)
	for s in g.build_steps():
		s.call()
		await process_frame
	return g

func _run() -> void:
	var g = await make_game()
	g.saves.wipe()
	g.new_game()
	await create_timer(1.5).timeout
	g.dialogue.stop()
	g.hud.show_dialogue({})
	g.state = "play"

	print("-- sauvegarde pendant une traversée")
	g.story.seq = "passage"
	g.story.set_event("talkie")
	g.story.checkpoint = "cp_toit"
	for c in g.cams.values():
		c.active = false
	var p: Node3D = g.passages["p_lift"]
	await frames(40)   # la tolérance (0,3 s) laisse retomber l'état « vu »
	var r: String = p.begin_link()
	await frames(100)
	if p.state != Passage.LINKED:
		print("    begin_link=", r, " state=", p.state, " raw=", p.raw, " stable=", p.stable)
	check(p.state == Passage.LINKED, "passage relié")
	var e: Node3D = p.end_a
	g.player.place(e.global_transform * Vector3(0, 0.1, 0.3), 0.0)   # dans le seuil
	await frames(2)
	check(not g.is_safe_now(), "dans un seuil, la position n'est pas sûre")
	g._save_now()
	var d: Dictionary = g.saves.load_latest()
	check(d.get("player", {}).get("safe", true) == false, "la sauvegarde ne retient pas une position dans un seuil")
	check(d.get("story", {}).get("checkpoint", "") == "cp_toit", "elle retient le point de reprise")
	g.player.place(Vector3(14, 0.2, -3.5), 0.0)
	await frames(20)
	check(g.is_safe_now(), "sur l'avenue, la position est sûre")
	g._save_now()
	d = g.saves.load_latest()
	check(d.get("player", {}).get("safe", false) == true, "position sûre enregistrée")
	g.player.place(Vector3(70, 0.2, 0), 0.0)
	await frames(20)
	check(not g.is_safe_now(), "dans la chicane de la boucle, on reprend au point de reprise")

	print("-- reprise après une sauvegarde au milieu d'un lien")
	g.player.place(e.global_transform * Vector3(0, 0.1, 0.3), 0.0)
	await frames(2)
	g._save_now()
	g.queue_free()
	await frames(3)
	var g2 = await make_game()
	g2.load_game()
	await frames(10)
	check(g2.story.seq == "passage", "séquence restaurée")
	check(g2.player.global_position.distance_to(g2.world.points["cp_toit"]) < 1.5, "le joueur repart du point de reprise, pas du seuil")
	check(g2.passages["p_lift"].state == Passage.NORMAL, "les liens ne sont jamais restaurés (pas d'état fragile)")
	check(not g2.world.doors["velos"].is_open and g2.world.doors["velos"].locked, "les portes des passages sont refermées")

	print("-- état du monde reconstruit depuis le récit et la mémoire")
	g2.story.seq = "passage"
	g2.memory.set_flag("malik", "helps")
	g2.memory.set_flag("elise", "waited")
	g2.memory.set_flag("bernard", "suspicious")
	g2.story.set_event("local_done")
	g2.start_bache()
	await frames(5)
	g2.queue_free()
	await frames(3)
	var g3 = await make_game()
	g3.load_game()
	await frames(10)
	check(g3.story.seq == "bache", "séquence 4 restaurée")
	check(g3.world.props["bache"].get_node("Tarp").visible, "bâche tendue")
	check(not g3.cams["cam_venelle"].active, "caméra de la venelle coupée (Malik)")
	check(g3.world.props["drap"].visible and g3.world.props["drap"].get_meta("body").collision_layer == 4, "drap tendu et opaque aux caméras (Élise)")
	check(g3.story.event("bernard_guarding") == true, "Bernard garde la venelle")
	check(g3.world.props["table_bernard"].position.distance_to(Vector3(-3.5, 0, 5.4)) < 0.1, "sa table barre l'entrée de la venelle")
	check(g3.nora_point == "nora_place", "Nora attend sur la place")

	print("-- fichiers corrompus")
	g3._save_now()
	g3.story.minutes += 30.0
	g3._save_now()
	var newest := ""
	var oldest := ""
	var orders := {}
	for i in 2:
		var f := FileAccess.open("%s/save_%d.json" % [DIR, i], FileAccess.READ)
		var j: Dictionary = JSON.parse_string(f.get_as_text())
		orders[i] = int(j["order"])
	var ni: int = 0 if orders[0] > orders[1] else 1
	var fw := FileAccess.open("%s/save_%d.json" % [DIR, ni], FileAccess.WRITE)
	fw.store_string("{\"version\":1,\"order\":99,\"check\":\"0000\",\"payload\":\"{tronqué")
	fw.close()
	var d2: Dictionary = g3.saves.load_latest()
	check(g3.saves.last_status == "fallback", "sauvegarde la plus récente illisible : repli sur la précédente")
	check(not d2.is_empty() and d2["story"]["seq"] == "bache", "la précédente est intacte")
	var fw2 := FileAccess.open("%s/save_%d.json" % [DIR, 1 - ni], FileAccess.WRITE)
	fw2.store_string("n'importe quoi")
	fw2.close()
	var d3: Dictionary = g3.saves.load_latest()
	check(g3.saves.last_status == "corrupt" and d3.is_empty(), "deux fichiers illisibles : signalé, sans planter")
	g3.load_notice = ""
	g3.show_title()
	await frames(2)
	check(g3.load_notice != "", "l'écran titre l'annonce : « %s »" % g3.load_notice)
	g3.new_game()
	await create_timer(1.6).timeout
	check(g3.saves.load_latest().get("story", {}).get("seq", "") == "rondpoint", "une nouvelle partie réécrit une sauvegarde saine")

	print("-- réglages")
	g3.settings.set_value("sensitivity", 1.7)
	g3.settings.set_value("left_handed", true)
	g3.settings.save_file()
	var s2 = g3.Settings.new()
	s2.path = DIR + "/settings.cfg"
	s2.load_file()
	check(is_equal_approx(float(s2.get_value("sensitivity")), 1.7) and s2.get_value("left_handed") == true, "réglages relus après redémarrage")
	print("== save_test : ", passes, " ok, ", fails, " échec(s)")
	quit(1 if fails > 0 else 0)
