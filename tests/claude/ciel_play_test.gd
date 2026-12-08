extends SceneTree
## Partie scriptée du chapitre 1, dans le vrai quartier, avec les vraies caméras.
## Le joueur est déplacé par son entrée de mouvement (comme le joystick) ; les actions passent par
## les mêmes fonctions que les boutons. Variante choisie par argument :
##   godot --headless --fixed-fps 60 -s tests/claude/ciel_play_test.gd -- aide|exploration porte|nora
## « aide » : Malik en privé + attente avec Élise ; « exploration » : parler en public, Bernard garde,
## le joueur pousse le chariot et profite de la ronde.
const Game = preload("res://ciel/game.gd")
const Passage = preload("res://ciel/rules/passage.gd")
const Lines = preload("res://ciel/narrative/lines_fr.gd")
var game
var fails := 0
var passes := 0
var route := "aide"
var ending := "porte"
var log_lines: Array = []
var jumped := false      # le joueur a été déplacé par un passage ou la boucle : on arrête de marcher

func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
		print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what, "   [pos=", game.player.global_position, " seq=", game.story.seq, " state=", game.state, "]")

func _init() -> void:
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func seconds(s: float) -> void:
	await frames(int(s * 60))

## Marche en ligne droite vers un point (entrée joystick), jusqu'à y être ou expiration.
func walk_to(p: Vector3, timeout := 30.0, tol := 0.45) -> bool:
	var t := 0.0
	jumped = false
	while t < timeout:
		if jumped:
			game.player.move = Vector2.ZERO
			return true
		var d: Vector3 = p - game.player.global_position
		d.y = 0
		if d.length() < tol:
			game.player.move = Vector2.ZERO
			return true
		game.player.set_view(atan2(-d.x, -d.z), game.player.pitch)
		game.player.move = Vector2(0, -0.85 if d.length() > 1.0 else -0.5)
		await physics_frame
		t += 1.0 / 60.0
	game.player.move = Vector2.ZERO
	return false

func walk_path(pts: Array, timeout := 60.0) -> bool:
	for p in pts:
		if jumped and pts.find(p) > 0:
			return true
		if not await walk_to(p, timeout):
			print("    bloqué avant ", p, " à ", game.player.global_position)
			return false
	return true

## Mène un dialogue : à chaque choix, prend le premier dont le texte contient un des mots donnés.
func converse(prefer: Array = []) -> void:
	var guard := 0
	while game.dialogue.active and guard < 40:
		guard += 1
		var d: Dictionary = game.dialogue.current()
		var ch: Array = d.get("choices", [])
		log_lines.append("%s: %s" % [d.get("name", ""), d.get("text", "")])
		if ch.is_empty():
			game.hud.dialogue_advance.emit()
		else:
			var pick: int = ch[0]["index"]
			var found := false
			for w in prefer:
				for c in ch:
					if String(c["text"]).contains(w):
						pick = c["index"]
						found = true
						break
				if found:
					break
			log_lines.append("  > " + str(ch.filter(func(c): return c["index"] == pick)[0]["text"]))
			game.hud.choice_made.emit(pick)
		await frames(2)

func talk_to(id: String, prefer: Array = []) -> bool:
	var r: Node3D = game.residents[id]
	var near: Vector3 = r.global_position + (game.player.global_position - r.global_position).normalized() * 1.4
	near.y = game.player.global_position.y
	await walk_to(near, 20.0, 0.6)
	game.talk(id)
	if not game.dialogue.active:
		return false
	await converse(prefer)
	return true

func open_door(id: String) -> void:
	var d: Node3D = game.world.doors[id]
	d.locked = false if not game._door_locks.get(id, false) else d.locked
	d.open()
	await frames(30)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		route = args[0]
	if args.size() > 1:
		ending = args[1]
	print("== Partie scriptée : approche=", route, " fin=", ending)
	game = Game.new()
	game.saves.dir = "user://ciel_test_play_" + route
	game.saves.wipe()
	root.add_child(game)
	for s in game.build_steps():
		s.call()
		await process_frame
	game.player.warped.connect(func(): jumped = true)
	game.player.looped.connect(func(_d): jumped = true)
	game.show_title()
	await process_frame
	game.new_game()
	await seconds(1.6)

	# ---------------------------------------------------------------- 1. rond-point
	print("-- séquence 1 : rond-point")
	check(game.dialogue.active and game.dialogue.npc == "gisele", "Gisèle ouvre la partie")
	await converse()
	check(game.story.event("intro_done") == true, "intro terminée")
	check(game.story.spoken_line != "", "réplique choisie mémorisée pour le double : « %s »" % game.story.spoken_line)
	# vers l'est par la rue du Stade : l'avenue puis la chicane
	game.player.place(Vector3(40, 0.2, 0.5), -PI * 0.5)
	await frames(5)
	var x0 := 60.0
	var ok := await walk_path([Vector3(x0 + 4, 0, 0), Vector3(x0 + 13, 0, 0), Vector3(x0 + 13, 0, 16), Vector3(x0 + 27, 0, 16), Vector3(x0 + 27, 0, 0), Vector3(x0 + 36, 0, 0)], 40.0)
	check(ok or game.story.event("looped") == true, "la chicane se parcourt à pied")
	check(game.story.event("looped") == true, "la rue du Stade ramène au quartier (boucle)")
	check(game.player.global_position.x < 0.0, "après le raccord, le joueur est côté rond-point (x=%.1f)" % game.player.global_position.x)
	check(game.story.seq == "oiseau", "séquence 2 ouverte après la boucle")
	check(game.anomalies.car_active or game.story.has("car_1"), "la voiture grise s'est engagée dans la chicane")

	# ---------------------------------------------------------------- 2. l'oiseau
	print("-- séquence 2 : l'oiseau")
	game.player.place(Vector3(14, 12.2, -10), 0.0)
	game.player.set_view(0.0, deg_to_rad(28))
	await frames(10)
	check(game.story.event("roof") == true, "arrivée sur le toit enregistrée (point de reprise)")
	var t := 0.0
	while not game.story.has("bird") and t < 50.0:
		await seconds(0.5)
		t += 0.5
	check(game.story.has("bird"), "ombre de l'oiseau observée depuis le toit (%.0f s)" % t)
	check(game.story.has_proof(), "le joueur a une preuve reproductible")
	check(game.story.notes.any(func(n): return n["kind"] == "obs"), "observation inscrite au carnet")
	# confidence : privée (Malik) ou publique (devant Gisèle et Pujol, sur la place)
	game.player.place(Vector3(-15.5, 0.2, 3.2), PI)
	await frames(10)
	if route == "aide":
		await open_door("boulangerie")
		game.residents["malik"].place_at(game.world.points["malik_comptoir"], 0.0)
		await walk_path([Vector3(-15.5, 0, 7.5), Vector3(-17.6, 0, 9.6)])
		check(game.bystanders("malik").is_empty(), "personne n'écoute au comptoir du fond")
		await talk_to("malik", ["comptoir du fond"])
		check(game.memory.malik_helps(), "Malik aidera (confidence privée)")
		# Élise, à l'arrêt : attendre avec elle
		game.player.place(Vector3(-28, 0.2, 5.5), 0.0)
		game.residents["elise"].place_at(game.world.points["elise_arret"], 0.0)
		await frames(10)
		await talk_to("elise", ["À personne", "Non.", "J'attends avec vous", "Oui."])
		check(game.elise_wait >= 0.0, "attente avec Élise commencée")
		await seconds(27.0)
		await converse()
		check(game.memory.elise_helps(), "Élise aidera (attente respectée)")
	else:
		# parler en public, sur la place, devant Gisèle et M. Pujol
		for id in ["gisele", "pujol"]:
			game.residents[id].place_at(game.world.points[id + "_place"], 0.0)
		# Bernard est parti chercher des chaises : il ne l'entendra que de la bouche de Gisèle
		game.residents["bernard"].place_at(Vector3(-34, 0, 3), 0.0)
		game.player.place(game.world.points["gisele_place"] + Vector3(1.5, 0.2, 0), 0.0)
		await frames(10)
		check(game.bystanders("gisele").size() > 0, "M. Pujol entend la conversation")
		await talk_to("gisele", ["oiseau"])
		check(game.memory.knows("pujol", "bird"), "Pujol a entendu (dit en public)")
		check(not game.memory.knows("bernard", "bird"), "Bernard, trop loin, n'a rien entendu")
		check(game.memory.pending.any(func(p): return p["to"] == "bernard"), "Gisèle va le répéter à Bernard")
		var tt := 0.0
		while not game.memory.knows("bernard", "bird") and tt < 150.0:
			await seconds(1.0)
			tt += 1.0
		check(game.memory.knows("bernard", "bird"), "Bernard l'a appris (%.0f s), en face à face" % tt)
		check(game.memory.source("bernard", "bird") == "gisele", "Bernard sait que ça vient de Gisèle")
		check(game.memory.bernard_suspicious(), "Bernard devient méfiant")

	# ---------------------------------------------------------------- 3. premier passage
	print("-- séquence 3 : premier passage")
	game.residents["nora"].place_at(game.world.points["nora_muret"], 0.0)
	game.player.place(game.world.points["nora_muret"] + Vector3(1.4, 0.2, -0.6), 0.0)
	await frames(10)
	await talk_to("nora", ["oiseau", "voiture", "rue du Stade", "Raconte"])
	if game.story.seq != "passage":
		await talk_to("nora", ["oiseau", "voiture"])
	check(game.story.event("talkie") == true, "Nora donne le talkie")
	check(game.story.seq == "passage", "séquence 3 ouverte")
	# appel trop tôt : elle n'y est pas, et le dit
	game.nora_request()
	check(game._last_refusal == Lines.NORA["not_there"], "refus informatif : « %s »" % game._last_refusal)
	# le joueur va dans le hall pendant qu'elle marche
	game.player.place(Vector3(14, 0.2, -3.5), 0.0)
	await open_door("hall")
	await walk_to(Vector3(14, 0, -10.5), 20.0)
	var tn := 0.0
	while game.residents["nora"].global_position.distance_to(game.world.points["nora_arriere"]) > 1.5 and tn < 90.0:
		await seconds(0.5)
		tn += 0.5
	check(tn < 90.0, "Nora a marché jusqu'à l'arrière-boutique (%.0f s)" % tn)
	# appels : refus tant que la caméra du hall regarde, lien quand elle détourne
	var tw := 0.0
	while game.surv.who_sees(game.passages["p_lift"], "a").is_empty() and tw < 30.0:
		await seconds(0.1)
		tw += 0.1
	game.nora_request()
	check(String(game._last_refusal).contains("caméra du hall"), "Nora refuse quand la caméra du hall voit l'ascenseur : « %s »" % game._last_refusal)
	check(game.passages["p_lift"].state == Passage.NORMAL, "pas de lien sous le regard d'une caméra")
	var refusals := {}
	var linked := false
	var tl := 0.0
	while tl < 40.0:
		game.nora_request()
		refusals[game._last_refusal] = true
		await seconds(0.25)
		tl += 0.25
		if game.passages["p_lift"].state != Passage.NORMAL:
			break
	check(game.passages["p_lift"].state != Passage.NORMAL, "Nora commence à relier quand la caméra détourne (%.1f s)" % tl)
	var tk := 0.0
	while game.passages["p_lift"].state == Passage.LINKING and tk < 5.0:
		await seconds(0.1)
		tk += 0.1
	linked = game.passages["p_lift"].state == Passage.LINKED
	if not linked:
		# la caméra est revenue pendant la liaison : on réessaie au prochain creux
		var tr := 0.0
		while not linked and tr < 40.0:
			game.nora_request()
			await seconds(0.3)
			tr += 0.3
			linked = game.passages["p_lift"].state == Passage.LINKED
	check(linked, "passage ascenseur ↔ chambre froide relié")
	check(game.world.doors["ascenseur"].is_open, "les portes de l'ascenseur s'ouvrent")
	# traverser
	await walk_to(Vector3(14, 0, -15.0), 8.0, 0.3)
	await frames(20)
	var at_bakery: bool = game.player.global_position.distance_to(game.world.ends["froide"].global_position) < 4.0
	check(game.story.event("lift_done") == true, "le joueur a traversé")
	check(at_bakery, "le joueur ressort de la chambre froide (pos=%s)" % game.player.global_position)
	check(game.story.checkpoint == "cp_arriere", "point de reprise : arrière-boutique")
	await seconds(1.0)
	# ---------------------------------------------------------------- bilan
	print("== play_test ", route, "/", ending, " : ", passes, " ok, ", fails, " échec(s)")
	var f := FileAccess.open("user://ciel_play_dialogue_%s.txt" % route, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(log_lines))
	quit(1 if fails > 0 else 0)
