extends SceneTree
## Monde réel : chaque seuil de passage se franchit à pied dans les deux sens, la boucle se raccorde,
## chaque caméra voit son seuil quand rien ne la masque, et le drap / le bac / le chariot masquent.
const Game = preload("res://ciel/game.gd")
const Passage = preload("res://ciel/rules/passage.gd")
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
		await physics_frame

func _run() -> void:
	game = Game.new()
	game.saves.dir = "user://ciel_test_world"
	game.saves.wipe()
	root.add_child(game)
	for s in game.build_steps():
		s.call()
		await process_frame
	game.new_game()
	await create_timer(1.5).timeout
	game.dialogue.stop()
	game.hud.show_dialogue({})
	game.state = "play"
	game.story.seq = "passage"
	var warped := [false]
	game.player.warped.connect(func(): warped[0] = true)

	print("-- caméras : chaque seuil surveillé est vu quand rien ne masque")
	var expect := {"cam_hall": ["p_lift", "a"], "cam_cour": ["p_local", "a"], "cam_toit": ["p_local", "b"], "cam_venelle": ["p_ciel", "a"]}
	for cid in expect:
		var c: Node3D = game.cams[cid]
		var p: Node3D = game.passages[expect[cid][0]]
		var seen_once := false
		for i in int(c.cycle() * 10) + 2:
			c._t = i * 0.1
			c._apply(0.0)
			var res := []
			for q in p.checkpoints(expect[cid][1]):
				res.append(c.sees(q, game.get_world_3d().direct_space_state))
			if res.has(0):
				seen_once = true
				break
		check(seen_once, "%s voit %s/%s au moins une fois par cycle" % [cid, expect[cid][0], expect[cid][1]])

	print("-- seuils franchissables dans les deux sens")
	for c in game.cams.values():
		c.active = false
	for pid in ["p_lift", "p_local", "p_ciel"]:
		var p: Node3D = game.passages[pid]
		for which in ["a", "b"]:
			p.restore_state({})
			await frames(2)
			check(p.begin_link() == "", "%s : liaison acceptée sans caméra" % pid)
			await frames(int(60 * 1.6))
			check(p.state == Passage.LINKED, "%s relié" % pid)
			var e: Node3D = p.end_a if which == "a" else p.end_b
			var other: Node3D = p.end_b if which == "a" else p.end_a
			game.player.place(e.global_transform * Vector3(0, 0.2, 1.8), 0.0)
			await frames(3)
			var target: Vector3 = e.global_transform * Vector3(0, 0, -2.0)
			var d: Vector3 = target - game.player.global_position
			game.player.set_view(atan2(-d.x, -d.z), 0.0)
			game.player.move = Vector2(0, -0.6)
			warped[0] = false
			var t := 0
			while not warped[0] and t < 300:
				await physics_frame
				t += 1
			game.player.move = Vector2.ZERO
			await frames(30)
			var near: float = game.player.global_position.distance_to(other.global_position)
			check(warped[0] and near < 3.0, "%s : entrer par %s mène devant l'autre seuil (%.1f m)" % [pid, which, near])
			# on peut s'éloigner du seuil d'arrivée (pas coincé)
			var before: Vector3 = game.player.global_position
			game.player.move = Vector2(0, -0.6)
			await frames(60)
			game.player.move = Vector2.ZERO
			check(game.player.global_position.distance_to(before) > 0.8, "%s : on s'éloigne librement de l'arrivée" % pid)
			p.restore_state({})
			await frames(5)
	for c in game.cams.values():
		c.active = true

	print("-- boucle : raccord invisible dans la vraie chicane")
	game.player.place(Vector3(70, 0.2, 16), -PI * 0.5)
	var looped := [0]
	game.player.looped.connect(func(_d): looped[0] += 1)
	game.player.move = Vector2(0, -0.8)
	await frames(240)
	game.player.move = Vector2.ZERO
	check(looped[0] == 1, "un raccord en traversant x=80")
	check(game.player.global_position.x < -85.0 and game.player.global_position.x > -100.0, "on continue dans la chicane d'entrée (x=%.1f)" % game.player.global_position.x)
	game.player.set_view(PI * 0.5, 0.0)
	game.player.move = Vector2(0, -0.8)
	await frames(240)
	game.player.move = Vector2.ZERO
	check(looped[0] == 2, "raccord inverse en revenant")

	print("-- occultations")
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var cv: Node3D = game.cams["cam_venelle"]
	var pc: Node3D = game.passages["p_ciel"]
	var sheet: Node3D = game.world.props["drap"]
	cv._t = 0.0
	var seen_any := func() -> bool:
		for q in pc.checkpoints("a"):
			if cv.sees(q, space) == 0:
				return true
		return false
	# trouver un instant où la caméra de la venelle voit la porte
	var tt := 0.0
	while not seen_any.call() and tt < cv.cycle():
		tt += 0.1
		cv._t = tt
		cv._apply(0.0)
	check(seen_any.call(), "la caméra de la venelle voit la porte de service")
	sheet.visible = true
	sheet.get_meta("body").collision_layer = 4
	await frames(3)
	check(not seen_any.call(), "le drap d'Élise masque la porte de service")
	sheet.visible = false
	sheet.get_meta("body").collision_layer = 0
	await frames(3)
	print("== world_test : ", passes, " ok, ", fails, " échec(s)")
	quit(1 if fails > 0 else 0)
