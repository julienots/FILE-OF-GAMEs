extends SceneTree
## Interface tactile et cycle de vie Android, simulés (aucun appareil) : deux doigts simultanés,
## bouton d'action, gaucher, taille des cibles, retour Android, passage en arrière-plan.
const Game = preload("res://ciel/game.gd")
var game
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
		await process_frame

func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = root.get_final_transform() * p   # coordonnées de fenêtre
	e.pressed = down
	Input.parse_input_event(e)

func drag(i: int, p: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = root.get_final_transform() * p
	e.relative = root.get_final_transform().basis_xform(rel)
	Input.parse_input_event(e)

func _run() -> void:
	game = Game.new()
	game.saves.dir = "user://ciel_test_ui"
	game.settings.path = "user://ciel_test_ui/settings.cfg"
	game.saves.wipe()
	root.add_child(game)
	for s in game.build_steps():
		s.call()
		await process_frame
	game.show_title()
	await frames(3)
	check(game.hud.menus.get_child_count() > 0, "écran titre affiché")
	game.new_game()
	await create_timer(1.5).timeout
	game.dialogue.stop()
	game.hud.show_dialogue({})
	game.state = "play"
	await frames(3)
	var vs: Vector2 = root.get_visible_rect().size
	print("   fenêtre ", vs, " · cible minimale ", game.hud.min_px, " px")

	print("-- deux doigts : marcher et regarder en même temps")
	var yaw0: float = game.player.yaw
	touch(0, Vector2(vs.x * 0.15, vs.y * 0.7), true)
	await frames(1)
	drag(0, Vector2(vs.x * 0.15, vs.y * 0.7 - 60), Vector2(0, -60))
	await frames(1)
	touch(1, Vector2(vs.x * 0.7, vs.y * 0.4), true)
	await frames(1)
	for k in 5:
		drag(1, Vector2(vs.x * 0.7 + 20 * (k + 1), vs.y * 0.4), Vector2(20, 0))
		await frames(1)
	check(game.player.move.y < -0.5, "le pouce gauche fait avancer (move=%s)" % game.player.move)
	check(absf(game.player.yaw - yaw0) > 0.05, "le doigt droit tourne la vue pendant que l'on marche")
	touch(1, Vector2(vs.x * 0.7 + 100, vs.y * 0.4), false)
	await frames(1)
	check(game.player.move.y < -0.5, "lever le doigt droit n'arrête pas la marche")
	touch(0, Vector2(vs.x * 0.15, vs.y * 0.7 - 60), false)
	await frames(1)
	check(game.player.move == Vector2.ZERO, "lever le pouce gauche arrête la marche")

	print("-- cibles et bouton d'action")
	var small := 1e9
	for k in game.hud._btn:
		var b: Control = game.hud._btn[k]
		small = minf(small, minf(b.size.x, b.size.y))
	check(small >= game.hud.min_px - 0.5, "boutons de jeu ≥ 48 dp (%.0f ≥ %.0f px)" % [small, game.hud.min_px])
	var hits := [0]
	game.hud.action_pressed.connect(func(): hits[0] += 1)
	var ab: Control = game.hud._btn["action"]
	ab.visible = true
	var c: Vector2 = ab.get_global_rect().get_center()
	var sc: Vector2 = c
	touch(2, sc, true)
	await frames(1)
	touch(2, sc, false)
	await frames(1)
	check(hits[0] == 1, "toucher le bouton d'action le déclenche une fois")
	check(game.player.move == Vector2.ZERO, "le bouton d'action ne lance pas le joystick")

	print("-- gaucher")
	game._on_option("left_handed", true)
	await frames(2)
	touch(0, Vector2(vs.x * 0.85, vs.y * 0.7), true)
	await frames(1)
	drag(0, Vector2(vs.x * 0.85, vs.y * 0.7 - 60), Vector2(0, -60))
	await frames(1)
	check(game.player.move.y < -0.5, "en mode gaucher, le joystick est à droite")
	touch(0, Vector2(vs.x * 0.85, vs.y * 0.7 - 60), false)
	await frames(1)
	game._on_option("left_handed", false)

	print("-- retour Android et arrière-plan")
	touch(0, Vector2(vs.x * 0.15, vs.y * 0.7), true)
	drag(0, Vector2(vs.x * 0.15, vs.y * 0.7 - 60), Vector2(0, -60))
	await frames(1)
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await frames(2)
	check(paused, "passage en arrière-plan : le jeu se met en pause")
	check(game.player.move == Vector2.ZERO, "et relâche les doigts posés")
	check(game.menu_stack == ["pause"], "le menu pause est ouvert")
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(2)
	check(not paused and game.state == "play", "retour Android depuis la pause : reprise")
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(2)
	check(paused and game.menu_stack == ["pause"], "retour Android en jeu : pause")
	game._on_menu("options")
	await frames(2)
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(2)
	check(game.menu_stack == ["pause"], "retour depuis les options : revient à la pause")
	game._on_menu("carnet")
	await frames(2)
	check(game.menu_stack.back() == "carnet", "carnet ouvert")
	game._on_menu("hint")
	await frames(2)
	check(game.story.notes.any(func(n): return n["kind"] == "indice"), "indice demandé inscrit au carnet")
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(2)
	check(not paused, "deux retours : on rejoue")
	print("== ui_test : ", passes, " ok, ", fails, " échec(s)")
	quit(1 if fails > 0 else 0)
