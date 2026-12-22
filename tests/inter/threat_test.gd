extends SceneTree
## Grande carte, Grand Noyé, chasseurs de l'Ordre, vie de la créature (Claude Inter, 2026-12-06).
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/inter/threat_test.gd
const HUNT = preload("res://hunt/hunt.gd")
const WORLD = preload("res://world.gd")
const GIANT = preload("res://hunt/giant.gd")
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("threat: " + msg)

func _initialize() -> void:
	run.call_deferred()

func wipe() -> void:
	for s in 2:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(HUNT.FILE + str(s)))

func ray(g, a: Vector3, b: Vector3) -> Dictionary:
	return g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))

func run() -> void:
	wipe()
	var g = HUNT.new()
	root.add_child(g)
	paused = false
	g.ui.show_page("play")
	for i in 4:
		await physics_frame
	var v = g.village

	# --- Grande carte
	check(g.world.wide and WORLD.ZONES.size() == 14, "wide map with six near and eight far places")
	check(ray(g, Vector3(40, 1, 0.5), Vector3(70, 1, 0.5)).is_empty(), "the east lane runs past the old edge (no wall at 56 m)")
	# v9 : le bord du monde est passé à 236 m (plus de mur à 116 m).
	check(ray(g, Vector3(100, 1, 0.5), Vector3(125, 1, 0.5)).is_empty(), "no wall at the old 116 m edge")
	# v10 : la grand-route est fermée par le rempart est de Saint-Gral ; le bord se mesure sur l'allée sud.
	var edge := ray(g, Vector3(0.5, 1, WORLD.WIDE_EDGE - 14.0), Vector3(0.5, 1, WORLD.WIDE_EDGE + 9.0))
	check(not edge.is_empty() and absf(edge.position.z - (WORLD.WIDE_EDGE - 1.0)) < 1.5, "world edge near 372 m")
	var crypt: Vector3 = WORLD.ZONES["Cimetière"][0] + Vector3(-6, 0, -4.5)
	check(not ray(g, crypt + Vector3(0, 1.5, 6), crypt + Vector3(0, 1.5, 0)).is_empty(), "the Verne crypt stands in the cemetery")
	var dam: Vector3 = WORLD.ZONES["Déversoir"][0]
	check(not ray(g, dam + Vector3(0, 2, -6), dam + Vector3(0, 2, 12)).is_empty(), "the spillway dam blocks the way")
	var trees_in_zones := false
	for k in WORLD.ZONES:
		var c: Vector3 = WORLD.ZONES[k][0]
		if not WORLD.wild_clearing(c) or not WORLD.wild_clearing(WORLD.ZONES[k][2].lerp(c, 0.5)):
			trees_in_zones = true
	check(not trees_in_zones, "places and their paths are kept clear of trees")
	check(v.restore_state({"v": 1, "r": v.serialize_state()["r"], "d": v.serialize_state()["d"]}), "village state still restores")

	# --- Créatures
	check(g.player.model.SPECIES.size() == 8, "eight creatures to play")
	g.set_species(7)
	check(g.player.model.forms[1].mesh != null and g.ui.texts["creature"].ends_with("Le Sans-Visage"), "the Faceless can be chosen")
	g.set_species(6)
	check(g.ui.texts["creature"].ends_with("La Mariée"), "the Bride can be chosen")
	g.set_species(0)

	# --- Grand Noyé
	var gi = g.giant
	g.air.clock = 150.0
	v.update_routine(true)
	gi.reset()
	g.player.position = Vector3(-45, 0.2, -45)
	for i in 30:
		gi.tick(0.1)
	check(gi.state == "sleep" and gi.pos.distance_to(GIANT.ROUTE[0]) < 1.0, "by day the giant sleeps in his pit")
	g.air.clock = 40.0
	v.update_routine(true)
	var p0: Vector3 = gi.pos
	for i in 100:
		gi.tick(0.1)
	check(gi.state == "roam" and gi.pos.distance_to(p0) > 10.0, "at night he walks the forest (%.1f m)" % gi.pos.distance_to(p0))
	# Il sent la créature à deux pas, la poursuit et l'écrase.
	g.hp = g.MAX_HP
	var face := Vector3(-sin(gi.yaw), 0, -cos(gi.yaw))
	g.player.position = gi.pos + face * 6.0 + Vector3(0, 0.2, 0)
	await physics_frame
	for i in 40:
		gi.tick(0.05)
	check(gi.state == "hunt", "he notices the creature and hunts it (%s)" % gi.state)
	for i in 60:
		g.player.position = gi.pos + face * 3.5 + Vector3(0, 0.2, 0)
		gi.tick(0.05)
	check(g.hp <= g.MAX_HP - gi.GRAB + 0.1, "his hand crushes the creature (vie %.0f)" % g.hp)
	# Réfugiée dans une maison, il ne peut rien.
	var hp_in: float = g.hp
	var house: Vector3 = v.frames[0] * Vector3(0, 0.2, 0)
	gi.pos = v.frames[0] * Vector3(0, 0, 9.0)
	gi.cooldown = 0.0
	gi.state = "hunt"
	g.player.position = house
	await physics_frame
	for i in 40:
		gi.tick(0.05)
	check(gi.state == "peer" and is_equal_approx(g.hp, hp_in), "inside a house the creature is out of his reach (%s)" % gi.state)
	for i in 160:
		gi.tick(0.05)
	check(gi.state == "roam", "he gives up and walks away")

	# --- Vie : effondrement et retour au repaire
	g.hp = 10.0
	g.player.position = Vector3(20, 0.2, 1)
	g.hurt(30.0, "test")
	check(g.hp == g.MAX_HP and g.player.position.distance_to(g.lair_door()) < 0.5, "at zero the creature collapses and wakes at the lair")
	g.hp = 50.0
	g._hurt_t = 99.0
	g.player.position = g.lair_door()
	await physics_frame
	g._process(1.0)
	check(g.hp > 50.0, "health comes back at the lair")

	# --- Lore : pages et prologue animé
	var lore = g.lore
	check(lore.PAGES.size() == 10, "ten pages of lore hidden in the world")
	var blocked := 0
	for pg in lore.PAGES:
		var at: Vector3 = pg[2]
		if not ray(g, at + Vector3(0, 3, 0), at + Vector3(0, 0.1, 0)).is_empty():
			blocked += 1
	check(blocked == 0, "no page is buried inside a wall or a tree (%d)" % blocked)
	g.player.position = lore.PAGES[0][2] + Vector3(0.6, 0.2, 0)
	await physics_frame
	g.refresh()
	check(g.ui.objective.contains("Une page déchirée"), "prompt next to a page")
	g.action("interact")
	check(g.ui.page == "read" and g.ui.end_title == lore.PAGES[0][1], "Agir reads the page")
	g.ui.dispatch("back")
	check(g.ui.page == "play" and lore.found.has("registre"), "back to the hunt, page remembered")
	g.refresh()
	check(g.ui.journal.contains("Pages retrouvées : 1 / 10") and g.ui.journal.contains("passeur"), "the page is copied in the journal")
	lore.play()
	check(lore.playing and not g.ui.visible and lore._cam.current, "the animated prologue takes the camera, the HUD hides")
	for i in 30:
		lore._process(0.5)
	check(lore.playing and lore._caption.text == lore.SHOTS[2][3], "prologue moves from shot to shot with its narration")
	lore._process(40.0)
	await process_frame
	check(not lore.playing and g.ui.visible and g.player.camera.current and lore.seen, "prologue ends, control comes back")
	lore.play()
	lore._t = 1.0
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	lore._input(tap)
	check(not lore.playing, "a touch skips the prologue")

	# --- Chasseurs de l'Ordre
	var hu = g.hunters
	g.air.clock = 150.0
	v.reset()
	g.alert = 0.0
	v.update_routine(true)
	g.player.position = Vector3(-45, 0.2, -45)
	for i in 10:
		v._process(0.1)
	var at_camp := 0
	for w in hu.list:
		if w["state"] == "camp" and (w["pos"] as Vector3).distance_to(hu.CAMP) < 4.0:
			at_camp += 1
	check(hu.list.size() == 3 and at_camp == 3, "by day the three hunters stay at their camp (%d)" % at_camp)
	g.air.clock = 40.0
	v.update_routine(true)
	var h0: Vector3 = hu.list[0]["pos"]
	for i in 100:
		v._process(0.1)
	check(hu.list[0]["state"] == "beat" and hu.list[0]["pos"].distance_to(h0) > 8.0, "at night they beat the woods with torches")
	g.alert = 60.0
	v.alert = 60.0
	v._process(0.1)
	check(hu.list[1]["state"] == "hunt", "high alert: they march on the village")
	# L'un d'eux voit la créature : il la met en joue et tire.
	var shots := [0, 0]
	hu.shot.connect(func(_id, hit): shots[0] += 1; shots[1] += int(hit))
	var odile: Dictionary = hu.list[1]
	odile["path"] = []
	odile["wait"] = 99.0
	odile["reload"] = 0.0
	hu._put(odile, Vector3(30, 0, 0.5), PI * 0.5)
	g.hp = g.MAX_HP
	g.player.position = Vector3(22, 0.2, 0.5)
	await physics_frame
	for i in 30:
		hu._perceive(0.15)
	check(shots[0] >= 1, "a hunter who sees the creature aims and fires (%d shots)" % shots[0])
	check(shots[1] == 0 or g.hp < g.MAX_HP, "a bullet that hits wounds the creature (vie %.0f)" % g.hp)
	# Le tuer par-derrière : pas de coup de feu.
	var gaspard: Dictionary = hu.list[2]
	gaspard["path"] = []
	gaspard["wait"] = 99.0
	hu._put(gaspard, Vector3(-30, 0, 0.5), 0.0)
	var before: int = shots[0]
	g.player.position = Vector3(-30, 0.2, 1.1)
	var hit: Dictionary = v.attack(g.player.global_position)
	check(not hit.is_empty() and hit["name"] == "Gaspard le Muet" and gaspard["state"] == "dead" and shots[0] == before, "a hunter killed from behind does not fire")
	check(gaspard["model"].gore > 0.9 and not gaspard["lantern"].visible, "torch out, body bloodied")
	# Corps traîné loin dans la grande forêt : la sauvegarde le garde.
	gaspard["pos"] = Vector3(95, 0, 60)
	check(g.save_game(), "save with a hunter's body far in the woods")
	g.ready_to_save = false
	root.remove_child(g)
	g.free()
	g = HUNT.new()
	root.add_child(g)
	for i in 3:
		await physics_frame
	check(g.lore.found.has("registre") and g.lore.seen, "pages read and prologue seen are saved")
	check(g.hunters.list[2]["state"] == "dead" and (g.hunters.list[2]["pos"] as Vector3).distance_to(Vector3(95, 0, 60)) < 0.1, "the far body is restored")
	check(g.dread.bank.is_empty() or g.dread.bank.has("roar"), "giant and forest sounds in the bank")
	g.air.clock = 60.0
	g.air.night = 1.0
	g._process(0.016)
	check(g.fireflies.emitting and g.fireflies.global_position.distance_to(g.player.global_position) < 0.5, "fireflies around the creature at night")
	g.air.night = 0.0
	g._process(0.016)
	check(not g.fireflies.emitting, "no fireflies by day")
	g.ready_to_save = false
	wipe()
	print("threat checks %d, failures %d" % [checks, failures])
	quit(1 if failures else 0)
