extends SceneTree
## LE CIEL EST BAS · tests indépendants des règles (Claude).
## Caméras, occultation, tolérance, liaison de Nora, sécurité de traversée, boucle,
## mémoire des habitants (privé / public), sauvegarde versionnée et secours.
## Lancer : godot --headless -s tests/claude/ciel_rules_test.gd
const Tuning = preload("res://ciel/core/tuning.gd")
const Cam = preload("res://ciel/rules/surveillance_camera.gd")
const Passage = preload("res://ciel/rules/passage.gd")
const Surveillance = preload("res://ciel/rules/surveillance.gd")
const Loop = preload("res://ciel/rules/loop.gd")
const Memory = preload("res://ciel/people/memory.gd")
const SaveStore = preload("res://ciel/core/save_store.gd")
const Story = preload("res://ciel/core/story.gd")

var passed := 0
var failed := 0

func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("ÉCHEC : ", what)

func _initialize() -> void:
	run()

func box(parent: Node, pos: Vector3, size: Vector3, layer: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var s := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	s.shape = sh
	b.add_child(s)
	parent.add_child(b)
	b.global_position = pos
	return b

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var surv := Surveillance.new()
	world.add_child(surv)

	# Caméra fixe à l'origine, 3 m de haut, qui regarde vers -Z, légèrement vers le bas.
	var c1 := Cam.new()
	c1.cam_id = "c1"
	c1.label = "la caméra d'essai"
	c1.pitch = -5.0
	world.add_child(c1)
	c1.position = Vector3(0, 3, 0)
	surv.add_camera(c1)

	# Passage : A à 12 m devant la caméra, B loin derrière un mur (hors champ).
	var a := Node3D.new()
	world.add_child(a)
	a.position = Vector3(0, 0, -12)          # +Z local tourné vers la caméra : on approche depuis la caméra
	var b := Node3D.new()
	world.add_child(b)
	b.position = Vector3(40, 0, 40)
	b.rotation.y = PI * 0.5
	var p := Passage.new()
	p.passage_id = "p_test"
	world.add_child(p)
	p.setup(a, b)
	surv.add_passage(p)
	await frames(3)

	# 1. Cône : portée, champ
	check(c1.in_cone(Vector3(0, 1, -12)) == Cam.SEES, "le seuil A est dans le champ")
	check(c1.in_cone(Vector3(0, 1, 12)) == Cam.OUT_OF_VIEW, "derrière la caméra : hors champ")
	check(c1.in_cone(Vector3(0, 1, -50)) == Cam.TOO_FAR, "au-delà de la portée")
	check(c1.in_cone(Vector3(20, 1, -12)) == Cam.OUT_OF_VIEW, "trop sur le côté : hors champ")

	# 2. Une caméra suffit à verrouiller
	surv.measure()
	check(p.raw["a"] == true and p.raw["b"] == false, "mesure brute : A vu, B libre")
	await frames(30)
	check(p.stable["a"] == true, "A vu de façon stable")
	check(p.begin_link() == "seen_a", "Nora refuse : A est vu")
	check(p.state == Passage.NORMAL, "refus : rien ne change")

	# 3. Occultation : un obstacle de la couche prévue coupe la ligne de vue
	var wall := box(world, Vector3(0, 1.5, -8), Vector3(6, 3.2, 0.3), Tuning.LAYER_OCCLUDER)
	await frames(30)
	check(p.stable["a"] == false, "A masqué par un obstacle prévu")
	# un obstacle de la couche « monde » seulement (vitre, grillage) ne masque pas
	wall.collision_layer = Tuning.LAYER_WORLD
	await frames(30)
	check(p.stable["a"] == true, "une vitre (couche monde seule) ne masque pas la caméra")
	wall.collision_layer = Tuning.LAYER_OCCLUDER
	await frames(30)

	# 4. Deux caméras : si l'une voit, c'est verrouillé
	var c2 := Cam.new()
	c2.cam_id = "c2"
	c2.label = "la deuxième caméra"
	c2.pitch = -5.0
	world.add_child(c2)
	c2.position = Vector3(-10, 3, -12)
	c2.rotation.y = 0.0
	c2.yaw_center = -90.0                     # regarde vers +X, donc vers A
	c2.head.rotation_degrees.y = -90.0
	surv.add_camera(c2)
	await frames(30)
	check(p.stable["a"] == true and p.seen_by["a"].has("la deuxième caméra"), "une seule caméra qui voit suffit")
	c2.active = false
	await frames(30)
	check(p.stable["a"] == false, "caméra éteinte : ne voit plus")

	# 5. Tolérance : une alternance plus rapide que le seuil ne fait pas clignoter l'état
	var flips := 0
	var last: bool = p.stable["a"]
	for i in 40:
		wall.collision_layer = Tuning.LAYER_WORLD if i % 2 == 0 else Tuning.LAYER_OCCLUDER
		surv.measure()
		p.step(0.1)
		if p.stable["a"] != last:
			flips += 1
			last = p.stable["a"]
	check(flips == 0, "aucun clignotement sous la tolérance (%d bascules)" % flips)
	wall.collision_layer = Tuning.LAYER_OCCLUDER
	await frames(30)

	# 6. Liaison : réussit hors champ, échoue proprement si une caméra revient pendant le travail
	check(p.begin_link() == "", "Nora commence à relier")
	var failed_reason := [""]
	p.link_failed.connect(func(r, _l): failed_reason[0] = r)
	wall.collision_layer = Tuning.LAYER_WORLD   # la caméra retrouve la vue avant la fin
	await frames(40)
	check(p.state == Passage.NORMAL and failed_reason[0] == "seen_a", "échec propre pendant la liaison")
	wall.collision_layer = Tuning.LAYER_OCCLUDER
	await frames(30)
	check(p.begin_link() == "", "nouvel essai")
	await frames(int((Tuning.LINK_TIME + 0.3) * 60))
	check(p.state == Passage.LINKED, "passage relié")

	# 7. Traversée sûre : le corps entre dans A, la caméra retrouve la vue, le transfert se termine
	var body := Node3D.new()
	world.add_child(body)
	body.global_position = a.global_transform * Vector3(0, 0, 0.5)
	p.track(body)
	await frames(2)
	wall.collision_layer = Tuning.LAYER_WORLD   # caméra : vue retrouvée au mauvais moment
	await frames(30)
	check(p.state == Passage.LINKED, "lien tenu tant que la traversée est en cours")
	body.global_position = a.global_transform * Vector3(0, 0, -0.2)
	await frames(2)
	var at_b: Vector3 = b.global_transform.affine_inverse() * body.global_position
	check(absf(at_b.z - 0.2) < 0.05 and absf(at_b.x) < 0.05, "transfert terminé devant B (%s)" % str(at_b))
	await frames(5)
	check(p.state == Passage.NORMAL, "destination habituelle rétablie dès le seuil libre")

	# 8. Demi-tour dans le seuil : pas de transfert
	wall.collision_layer = Tuning.LAYER_OCCLUDER
	await frames(30)
	p.begin_link()
	await frames(int((Tuning.LINK_TIME + 0.3) * 60))
	body.global_position = a.global_transform * Vector3(0, 0, 0.4)
	await frames(2)
	body.global_position = a.global_transform * Vector3(0, 0, 1.5)
	await frames(2)
	var near_a: Vector3 = a.global_transform.affine_inverse() * body.global_position
	check(near_a.distance_to(Vector3(0, 0, 1.5)) < 0.01, "demi-tour : le corps reste devant A")
	# occupation
	check(p.occupied_by([body]) == null, "corps à 1,5 m : seuil libre")
	body.global_position = a.global_transform * Vector3(0, 0, 0.6)
	check(p.occupied_by([body]) == body, "quelqu'un dans le seuil l'occupe")
	p.untrack(body)
	p.cancel_link()
	await frames(2)

	# 9. Balayage déterministe
	var c3 := Cam.new()
	c3.sweep = 40.0
	c3.yaw_center = 10.0
	check(absf(c3.yaw_at(0.0) - (-30.0)) < 0.01, "balayage : départ à gauche")
	var travel := 80.0 / c3.speed
	check(absf(c3.yaw_at(travel + 0.5) - 50.0) < 0.01, "balayage : pause à droite")
	check(absf(c3.yaw_at(c3.cycle() + 1.0) - c3.yaw_at(1.0)) < 0.001, "balayage : périodique")
	c3.free()

	# 10. Boucle du rond-point : deux sens, traversées répétées, jamais hors du décor
	check(Loop.wrap_offset(Vector3(80.2, 0, 6)).x == -Tuning.LOOP_OFFSET, "sortie → entrée")
	check(Loop.wrap_offset(Vector3(-90.2, 0, 6)).x == Tuning.LOOP_OFFSET, "entrée → sortie (sens inverse)")
	check(Loop.wrap_offset(Vector3(0, 0, 0)) == Vector3.ZERO, "rien au milieu du quartier")
	var pos := Vector3(78.0, 0, 6.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ok_bounds := true
	for i in 5000:
		pos.x += rng.randf_range(-0.6, 0.6)
		pos += Loop.wrap_offset(pos)
		if pos.x > Loop.EXIT_PLANE or pos.x < Loop.ENTRY_PLANE:
			ok_bounds = false
	check(ok_bounds, "5000 pas aléatoires autour des raccords : toujours dans le quartier")
	var after := Vector3(80.05, 1, 6) + Loop.wrap_offset(Vector3(80.05, 1, 6))
	check(Loop.wrap_offset(after) == Vector3.ZERO, "pas de double saut juste après le raccord")

	# 11. Mémoire : la même information, en privé ou en public, ne produit pas le même résultat
	var m := Memory.new()
	m.player_says("bird", "malik", [], false)
	check(m.malik_helps(), "dit en privé à Malik : il aidera")
	check(not m.bernard_suspicious(), "privé : Bernard ne sait rien")
	for i in 100:
		m.tick(1.0)
	check(not m.knows("bernard", "bird"), "privé : rien ne fuit avec le temps")
	var m2 := Memory.new()
	m2.player_says("bird", "malik", ["gisele"], true)
	check(not m2.malik_helps(), "dit devant Gisèle : Malik se ferme")
	check(m2.knows("gisele", "bird") and not m2.knows("bernard", "bird"), "Gisèle a entendu, Bernard pas encore")
	var told := []
	for i in 60:
		told.append_array(m2.tick(1.0))
	check(m2.bernard_suspicious() and m2.bernard_source() == "gisele", "Gisèle l'a dit à Bernard, qui se méfie")
	check(told.size() == 1 and told[0]["from"] == "gisele", "la transmission est renvoyée pour être montrée")
	# Élise : rendez-vous respecté puis secret révélé en public
	var m3 := Memory.new()
	m3.set_flag("elise", "waited")
	check(m3.elise_helps(), "rendez-vous respecté : Élise aidera")
	m3.player_says("elise_secret", "bernard", ["elise", "gisele"], true)
	check(not m3.elise_helps() and m3.flag("elise", "closed"), "secret révélé en public : Élise ferme son accès")
	for i in 10:
		m3.tick(1.0)
	check(m3.source("bernard", "player_snoops") == "elise", "Élise prévient Bernard")
	# sauvegarde de la mémoire
	var m4 := Memory.new()
	m4.restore_state(JSON.parse_string(JSON.stringify(m2.serialize_state())))
	check(m4.bernard_suspicious() and m4.bernard_source() == "gisele", "mémoire restaurée après rechargement")

	# 12. Sauvegarde : aller-retour, secours si la dernière est illisible, reprise propre si tout l'est
	var dir := "user://ciel_test_%d" % Time.get_ticks_usec()
	var s := SaveStore.new(dir)
	check(not s.has_save() and s.load_latest().is_empty() and s.last_status == "none", "aucune sauvegarde")
	var st := Story.new()
	st.reset(Tuning.CLOCK_START)
	st.observe("bird", "L'ombre de l'oiseau.")
	st.decide("bird_public", false)
	check(s.save({"story": st.serialize_state(), "n": 1}), "première sauvegarde")
	check(s.save({"story": st.serialize_state(), "n": 2}), "deuxième sauvegarde")
	var back := s.load_latest()
	check(int(back.get("n", 0)) == 2 and s.last_status == "ok", "la plus récente est chargée")
	var st2 := Story.new()
	st2.restore_state(back["story"])
	check(st2.has("bird") and st2.decisions.get("bird_public") == false, "récit restauré")
	# corrompre la plus récente (save_1)
	var f := FileAccess.open(dir + "/save_1.json", FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"order\": 9, \"check\": \"x\", \"payload\": \"{tronqu")
	f.close()
	back = s.load_latest()
	check(int(back.get("n", 0)) == 1 and s.last_status == "fallback", "dernière illisible : reprise de la précédente")
	check(s.save({"n": 3}), "on peut sauvegarder par-dessus une génération illisible")
	check(int(s.load_latest().get("n", 0)) == 3, "la nouvelle sauvegarde est la plus récente")
	for i in 2:
		var g := FileAccess.open(dir + "/save_%d.json" % i, FileAccess.WRITE)
		g.store_string("n'importe quoi")
		g.close()
	check(s.load_latest().is_empty() and s.last_status == "corrupt", "tout illisible : signalé, reprise propre")
	s.wipe()

	print("ciel_rules_test : %d réussis, %d échecs" % [passed, failed])
	quit(1 if failed > 0 else 0)
