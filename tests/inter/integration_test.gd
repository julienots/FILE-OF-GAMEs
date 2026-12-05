extends SceneTree
## Intégration du repaire et des quêtes dans le jeu, sauvegarde v2 et migration v1 (Claude Inter).
## Lancer avec un dossier de données vide :
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/inter/integration_test.gd
const WORLD = preload("res://world.gd")
const LAIR_CODE = preload("res://lair/lair.gd")
const GAME = preload("res://game.gd")
const FILE = "user://deversoir"
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("integration: " + msg)

func _initialize() -> void:
	run.call_deferred()

func wipe() -> void:
	for i in 2:
		if FileAccess.file_exists(FILE + str(i)):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE + str(i)))

func write_raw(slot: int, data: String) -> void:
	var f := FileAccess.open(FILE + str(slot), FileAccess.WRITE)
	f.store_line(data.sha256_text())
	f.store_string(data)
	f.close()

func newest() -> Dictionary:
	## Contenu du fichier le plus récent : {"slot": n, "data": Variant}.
	var best := {}
	for slot in 2:
		var f := FileAccess.open(FILE + str(slot), FileAccess.READ)
		if not f:
			continue
		f.get_line()
		var parsed = JSON.parse_string(f.get_buffer(f.get_length() - f.get_position()).get_string_from_utf8())
		var gen := -1.0
		if parsed is Dictionary and parsed.get("core") is Array:
			gen = parsed["core"][1]
		elif parsed is Array:
			gen = parsed[1]
		if gen >= 0 and (best.is_empty() or gen > best["gen"]):
			best = {"slot": slot, "gen": gen, "data": parsed}
	return best

func spawn():
	var g = GAME.new()
	root.add_child(g)
	paused = false
	return g

func drop(g) -> void:
	g.ready_to_save = false
	root.remove_child(g)
	g.free()

func clear_lane(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, radius := .32) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = 2.55
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, a + Vector3.UP * 1.3)
	if not space.intersect_shape(q).is_empty():
		return false
	q.motion = b - a
	return space.cast_motion(q)[0] >= 1.

func at(g, local: Vector3) -> void:
	g.player.position = g.lair.to_global(local) + Vector3.UP * .2

func run() -> void:
	if FileAccess.file_exists(FILE + "0") or FileAccess.file_exists(FILE + "1"):
		push_error("Refusing to overwrite existing user saves. Run with temporary XDG_DATA_HOME.")
		quit(2)
		return

	# --- Placement du repaire et clairière
	var g = spawn()
	check(g.ready_to_save, "game ready")
	check(g.lair.is_inside_tree(), "lair in scene")
	check(g.lair.global_position.distance_to(WORLD.LAIR) < .01, "lair position")
	check(absf(g.lair.rotation.y - WORLD.LAIR_YAW) < .001, "lair yaw")
	var entrance: Vector3 = (g.lair.to_global(Vector3(0, 0, 1)) - g.lair.global_position).normalized()
	check(entrance.dot((Vector3.ZERO - WORLD.LAIR).normalized()) > .98, "entrance faces the crossroads")
	check(WORLD.lair_clearing(WORLD.LAIR) and not WORLD.lair_clearing(WORLD.LAIR + Vector3(20, 0, 0)), "clearing helper")
	var world = g.get_child(0)
	var spruce = world.primitives["spruce"]
	var trees := 0
	var close := 0
	for c in world.get_children():
		if c is MultiMeshInstance3D and c.multimesh.mesh == spruce:
			for k in c.multimesh.instance_count:
				var o: Vector3 = c.multimesh.get_instance_transform(k).origin
				trees += 1
				if Vector2(o.x - WORLD.LAIR.x, o.z - WORLD.LAIR.z).length() < WORLD.LAIR_CLEAR:
					close += 1
	check(trees > 500, "forest still planted (%d)" % trees)
	check(close == 0, "no tree within %.1f m of the lair (%d)" % [WORLD.LAIR_CLEAR, close])
	await physics_frame
	await physics_frame
	await physics_frame
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	check(clear_lane(space, WORLD.LAIR + entrance * 6.6, WORLD.LAIR + entrance * .5), "walk from the clearing into the lair")
	check(clear_lane(space, WORLD.LAIR + entrance * (WORLD.LAIR_PATH.y - .5), WORLD.LAIR + entrance * .5), "walk the path from the village edge into the lair")
	check(clear_lane(space, WORLD.LAIR + entrance * (WORLD.LAIR_PATH.y - .5), WORLD.LAIR + entrance * .5, g.player.BEAST_RADIUS), "the wider creature still walks into the lair (CREA-001)")

	# --- Nuit : lue sur l'atmosphère (0 = 18 h, 120 = 6 h)
	g.air.clock = 60.
	g.air._illuminate()
	check(g.is_night(), "clock 60 is night")
	g.air.clock = 180.
	g.air._illuminate()
	check(not g.is_night(), "clock 180 is day")

	# --- Quête « La lettre qui revient » : parler, lac, Murmure
	if g.player.monster:
		g.action("transform")
	g.player.position = g.people[0].model.position
	g.action("interact")
	check(g.quests.is_active("lettre"), "talk:Alma starts the letter quest")
	check(not g.ui.notes.is_empty(), "quest message queued for display")
	g.player.position = WORLD.LAKE + Vector3(9.5, .2, 0)
	g.track_places()
	check(g.lair.secret == LAIR_CODE.SECRET_HINTED, "lake visit hints the lair secret")
	check(int(g.quests.serialize_state()["q"]["lettre"]["step"]) == 1, "visit:lake advances the letter quest")
	g.track_places()
	check(g.lair.secret == LAIR_CODE.SECRET_HINTED, "lake visit counted once")
	g.player.position = g.people[0].model.position
	g.action("transform")
	check(g.quests.is_active("rumeur"), "form:monster starts the rumour quest")
	g.selected = 0
	g.cooldown = 0
	g.action("power")
	check(g.quests.is_done("lettre"), "scare:Alma:Murmure completes the letter quest")

	# --- Repaire : visite, décorations, secret
	at(g, Vector3.ZERO)
	g.track_places()
	check(g.lair.visits == 1, "entering the lair counts a visit")
	check(g.quests.is_active("nid"), "visit:lair starts the nest quest")
	check(g.lair.serialize_state()["visits"] == 1, "visit serialized")
	at(g, LAIR_CODE.SLOT_POS[0])
	check(g.lair.prompt_at(g.player.position) != "", "slot prompt")
	g.refresh()
	check(g.ui.objective.begins_with("Repaire · "), "objective shows the lair prompt")
	for n in 4:
		g.action("interact")
	check(g.lair.slots[0] == 1, "bed cycled four times")
	check(g.quests.is_done("nid"), "three distinct beds complete the nest quest")
	at(g, LAIR_CODE.SLOT_POS[1])
	g.action("interact")
	check(g.lair.slots[1] == 1, "trophy changed")
	at(g, LAIR_CODE.BASIN_POS)
	g.air.night = 1.
	if not g.player.monster:
		g.action("transform")
	g.action("interact")
	check(g.lair.secret == LAIR_CODE.SECRET_REVEALED, "basin revealed at night in creature form")
	check(g.quests.is_active("reflet"), "secret:lake starts the reflection quest")

	# --- Registre et carte
	g.refresh()
	check(g.ui.den is Vector3 and g.ui.den.distance_to(WORLD.LAIR) < .01, "lair pin on the map")
	check("Repaire · " in g.ui.journal and "Quêtes secondaires" in g.ui.journal, "journal lists lair and side quests")
	check("\n" in g.ui.objective, "side quest objective on the objective line")

	# --- Sauvegarde v2 et relecture
	check(g.save_game(), "save v2")
	var last := newest()
	check(last.get("data") is Dictionary and last["data"].get("v") == 2.0, "file is v2")
	check(last["data"].get("lair") is Dictionary and last["data"].get("quests") is Dictionary, "v2 carries lair and quests")
	drop(g)
	var h = spawn()
	check(h.heard & 1 == 1, "core restored")
	check(h.lair.slots[0] == 1 and h.lair.slots[1] == 1, "lair slots restored")
	check(h.lair.secret == LAIR_CODE.SECRET_REVEALED and h.lair.visits == 1, "lair secret and visits restored")
	check(h.quests.is_done("lettre") and h.quests.is_done("nid") and h.quests.is_active("reflet"), "quests restored")

	# --- Module corrompu : le reste de la sauvegarde reste valable
	last = newest()
	var broken: Dictionary = last["data"]
	broken["core"][1] = last["gen"] + 1
	broken["lair"] = {"v": 99, "slots": "x"}
	write_raw((int(last["gen"]) + 1) % 2, JSON.stringify(broken))
	drop(h)
	h = spawn()
	check(h.generation == int(last["gen"]) + 1, "newest file chosen despite bad lair")
	check(h.heard & 1 == 1 and h.quests.is_done("lettre"), "core and quests kept when lair is refused")
	check(h.lair.slots[0] == 0 and h.lair.slots[1] == 0 and h.lair.secret == 0, "refused lair stays default")
	drop(h)

	# --- Version inconnue : fichier ignoré, l'autre emplacement sert de secours
	last = newest()
	var future: Dictionary = last["data"].duplicate(true)
	future["v"] = 3
	future["core"][1] = last["gen"] + 1
	write_raw((int(last["gen"]) + 1) % 2, JSON.stringify(future))
	h = spawn()
	check(h.generation == int(last["gen"]), "unknown version ignored, backup slot used")
	drop(h)

	# --- Migration depuis le format v1 (tableau de 15 nombres)
	wipe()
	write_raw(1, JSON.stringify([1, 3, 1, 0, 0, 2, 0, 0, 5.0, 6.0, 30.0, 10, 0, 0, 0]))
	var m = spawn()
	check(m.generation == 3 and m.heard == 1 and m.secret == 2, "v1 core migrated")
	check(m.player.position.distance_to(Vector3(5, .2, 6)) < .01, "v1 position migrated")
	check(absf(m.people[0].fear - 10.) < .01, "v1 fear migrated")
	check(m.lair.slots[0] == 0 and m.lair.secret == 0 and m.quests.completed_count() == 0, "modules default after v1")
	check(m.save_game(), "save after migration")
	last = newest()
	check(last["data"] is Dictionary and last["data"].get("v") == 2.0 and int(last["gen"]) == 4, "migrated save rewritten as v2")
	drop(m)
	m = spawn()
	check(m.generation == 4 and m.heard == 1 and m.secret == 2, "migrated save reloads")

	# --- Nouvelle partie : repaire et quêtes remis à zéro
	at(m, LAIR_CODE.SLOT_POS[0])
	m.action("interact")
	m.player.position = m.people[1].model.position
	if m.player.monster:
		m.action("transform")
	m.action("interact")
	check(m.lair.slots[0] == 1 and m.quests.is_active("battant"), "state before reset")
	m.action("reset")
	check(m.lair.slots[0] == 0 and m.lair.visits == 0 and not m.quests.is_active("battant"), "reset clears lair and quests")
	drop(m)

	# --- Lieux mystérieux, dialogues, nuits, lac (REQ-005, REQ-006, WORLD-001)
	wipe()
	var q = spawn()
	for site in WORLD.PLACES:
		var node: Node3D = q.places.get_node(site)
		check(node.global_position.distance_to(WORLD.PLACES[site][0]) < .01, "world clearing follows the %s scene node" % site)
	var near_place := 0
	world = q.get_child(0)
	spruce = world.primitives["spruce"]
	for c in world.get_children():
		if c is MultiMeshInstance3D and c.multimesh.mesh == spruce:
			for k in c.multimesh.instance_count:
				if WORLD.place_clearing(c.multimesh.get_instance_transform(k).origin):
					near_place += 1
	check(near_place == 0, "no tree in the mystery clearings (%d)" % near_place)
	await physics_frame
	await physics_frame
	space = q.get_world_3d().direct_space_state
	check(not clear_lane(space, WORLD.LAKE + Vector3(12, 0, 0), WORLD.LAKE), "lake water blocks walking")

	# Dialogues : première rencontre canonique, puis répliques qui se souviennent des pouvoirs
	if q.player.monster:
		q.action("transform")
	q.player.position = q.people[0].model.position
	q.action("interact")
	check(q.ui.last_msg == "Alma · " + GAME.LINES[0], "first meeting keeps the canonical line")
	q.action("transform")
	q.selected = 0
	q.cooldown = 0
	q.action("power")
	check(q.dialogue.times("Alma", "Murmure") == 1, "power remembered by the dialogue engine")
	q.action("transform")
	q.player.position = q.people[0].model.position
	q.action("interact")
	check(q.ui.last_msg.begins_with("Alma · ") and q.ui.last_msg != "Alma · " + GAME.LINES[0], "later line differs from the first")

	# Nuits : compteur persistant, le puits demande trois nuits différentes
	var well: Vector3 = q.places.get_node("Puits").global_position + Vector3(1.6, .2, 0)
	var start_nights: int = q.nights
	for night in 3:
		q.air.night = 0.
		q.track_places()
		q.air.night = 1.
		q.track_places()
		check(q.nights == start_nights + night + 1, "night counted %d" % (night + 1))
		q.player.position = well
		check(q.places.prompt_at(q.player.position) != "", "well prompt")
		q.action("interact")
		q.action("interact")
	check(q.places.is_solved("Puits"), "well solved over three nights")
	check(q.sites_seen & 1 == 1, "well discovered")
	q.refresh()
	check(q.ui.sites.size() == 1 and q.ui.sites[0][1] == true, "solved well pinned on the map")
	check(q.quests.is_active("cinquieme"), "fragment starts the fifth-name quest")

	# Bornes dans l'ordre I à V
	var ring: Node3D = q.places.get_node("Bornes")
	for i in 5:
		q.player.position = ring.to_global(q.places._stone_pos(i)) + Vector3(0, .2, 0)
		q.action("interact")
	check(q.places.is_solved("Bornes"), "stones solved in order")

	# Barque : créature, par brume
	q.player.position = q.places.get_node("Barque").global_position + Vector3(0, .2, 0)
	check(q.places.prompt_at(q.player.position) != "", "boat prompt")
	if q.player.monster:
		q.action("transform")
	q.action("interact")
	check(not q.places.is_solved("Barque"), "boat refuses human arms")
	q.action("transform")
	q.air.mist = 1.
	q.action("interact")
	check(q.places.is_solved("Barque") and q.places.fragments() == 3, "boat pushed in the mist")
	q.player.position = Vector3(0, .2, 6)
	q.track_places()
	at(q, Vector3.ZERO)
	q.track_places()
	check(q.quests.is_done("cinquieme"), "fragments brought back to the lair")
	q.refresh()
	check("Fragments de mémoire · 3/3" in q.ui.journal, "fragments in the journal")

	# Sauvegarde : nuits, lieux et dialogues relus ; lieu corrompu sans perte du reste
	var saved_nights: int = q.nights
	var saved_seen: int = q.sites_seen
	check(q.save_game(), "save with places")
	drop(q)
	q = spawn()
	check(q.nights == saved_nights, "nights restored")
	check(q.places.fragments() == 3, "places restored")
	check(q.sites_seen == saved_seen and saved_seen > 0, "discovered sites restored")
	check(q.dialogue.times("Alma", "Murmure") == 1, "dialogue memory restored")
	last = newest()
	var bad: Dictionary = last["data"]
	bad["core"][1] = last["gen"] + 1
	bad["places"] = {"v": 1, "well": [1, 1], "stones": 9, "boat": "x", "solved": []}
	bad["nights"] = -4
	write_raw((int(last["gen"]) + 1) % 2, JSON.stringify(bad))
	drop(q)
	q = spawn()
	check(q.generation == int(last["gen"]) + 1 and q.places.fragments() == 0, "refused places stay default")
	check(q.nights == 0 and q.dialogue.times("Alma", "Murmure") == 1 and q.quests.is_done("cinquieme"), "bad nights ignored, other modules kept")
	q.action("reset")
	check(q.places.fragments() == 0 and q.dialogue.times("Alma", "Murmure") == 0 and q.sites_seen == 0, "reset clears places, sites and dialogue")
	drop(q)

	# REQ-008 : rumeurs différées. Murmure près d'Alma, Soline hors de portée, puis réunies 21 s.
	var r = spawn()
	wipe()
	for p in r.people:
		p.wait = 1000.
	var alma: Vector3 = r.people[0].model.position
	r.people[1].model.position = alma + Vector3(30, 0, 0)
	r.people[2].model.position = alma + Vector3(-30, 0, 30)
	r.people[3].model.position = alma + Vector3(0, 0, -30)
	r.player.monster = true
	r.player.position = alma + Vector3(1, .2, 0)
	r.selected = 0
	r.cooldown = 0.
	r.cast()
	check(r.rumors.count() == 1 and r.rumors.knows(0, 0), "a manifestation near Alma starts one rumour")
	check(r.place_of(r.player.position) in ["village", "lac", "repaire", "foret"], "manifestation place classified")
	check(r.place_of(WORLD.LAIR) == "repaire" and r.place_of(WORLD.LAKE + Vector3(9, 0, 0)) == "lac" and r.place_of(Vector3(60, 0, 60)) == "foret", "lair, lake and forest places")
	for p in r.people:
		p.flight = 0.
	r.people[1].model.position = alma + Vector3(1.5, 0, 0)
	var before: float = r.people[1].fear
	r.ui.notes.clear()
	var most := 0
	for i in 22:
		var n: int = r.ui.notes.size()
		r.spread_rumors(1.0)
		most = maxi(most, r.ui.notes.size() - n)
	check(r.people[1].fear > before, "Soline hears the rumour and fears more")
	check(r.rumors.line_for(1) != "", "Soline can repeat the rumour")
	check(most <= 1, "at most one whisper shown per frame")
	r.heard = 0b11
	r.player.monster = false
	r.player.position = r.people[1].model.position
	var lines := {}
	for i in 2:
		r.ui.toast("")
		r.talk()
		lines[r.ui.last_msg] = true
	check(lines.keys().any(func(l): return r.rumors.line_for(1) in l), "Soline repeats the rumour one time out of two")
	check(r.save_game(), "save with rumours")
	drop(r)
	r = spawn()
	check(r.rumors.count() == 1 and r.rumors.line_for(1) != "", "rumours restored from the save")
	r.action("reset")
	check(r.rumors.count() == 0 and r.rumors.line_for(1) == "", "new game clears rumours")
	drop(r)

	# CREA-001 : la créature occupe plus de place ; UI-006 : noms lisibles en encre papier cernée
	var c = spawn()
	var tag: Label3D = c.people[0]["tag"]
	check(tag.pixel_size >= 0.005 and tag.outline_size >= 8 and tag.modulate.v > 0.85, "witness names large, light ink with outline")
	check(is_equal_approx(c.player.capsule.radius, c.player.HUMAN_RADIUS), "human capsule radius")
	c.player.monster = true
	for i in 90:
		await physics_frame
	check(is_equal_approx(c.player.capsule.radius, c.player.BEAST_RADIUS), "creature capsule widens")
	c.player.monster = false
	for i in 90:
		await physics_frame
	check(is_equal_approx(c.player.capsule.radius, c.player.HUMAN_RADIUS), "human capsule restored")
	drop(c)

	print("Integration: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
