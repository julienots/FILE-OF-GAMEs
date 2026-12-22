extends SceneTree
## Monde immense, ville de Saint-Gral, faune, chasse et faim, gore renforcé, campagne (Claude Inter, 2026-12-07).
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/inter/wild_test.gd
const HUNT = preload("res://hunt/hunt.gd")
const WORLD = preload("res://world.gd")
const TOWN = preload("res://hunt/town.gd")
const STORY = preload("res://hunt/story.gd")
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("wild: " + msg)

func _initialize() -> void:
	run.call_deferred()

func wipe() -> void:
	for s in 2:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(HUNT.FILE + str(s)))

func ray(g, a: Vector3, b: Vector3) -> Dictionary:
	return g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))

func beast(g, kind: String) -> Dictionary:
	for a in g.fauna.list:
		if a["kind"] == kind and a["state"] != "dead":
			return a
	return {}

func run() -> void:
	wipe()
	var g = HUNT.new()
	root.add_child(g)
	paused = false
	g.ui.show_page("play")
	for i in 4:
		await physics_frame
	var v = g.village

	# --- Monde immense
	check(WORLD.WIDE_EDGE >= 236.0, "world is 472 m across")
	check(g.world.get_node_or_null("LaVive") != null, "the river la Vive flows west of the village")
	var bx := WORLD.river_x(0.0)
	check(not ray(g, Vector3(bx - 3, 0.95, -4), Vector3(bx - 3, 0.95, 4)).is_empty(), "bridge railings over the river on the west lane")
	check(WORLD.in_river(Vector3(WORLD.river_x(100.0), 0, 100)) and not WORLD.in_river(Vector3(0, 0, 0)), "river test function")
	check(g.grass != null and g.grass.multimesh.instance_count > 1500, "grass tufts around the creature (%d)" % g.grass.multimesh.instance_count)
	g.player.position = Vector3(-120, 0.2, -170)
	await process_frame
	g.grass._process(0.0)
	check(g.grass.global_position.distance_to(Vector3(-120, 0, -170)) < 2.0, "grass follows the creature")

	# --- Saint-Gral
	var C: Vector3 = WORLD.TOWN_CENTER
	var HALF_T: float = WORLD.TOWN_HALF
	check(ray(g, Vector3(120, 1.2, 0.5), Vector3(150, 1.2, 0.5)).is_empty(), "the high road enters the town through its gate")
	check(not ray(g, Vector3(C.x - WORLD.TOWN_HALF - 3, 1.5, 20), Vector3(C.x - WORLD.TOWN_HALF + 3, 1.5, 20)).is_empty(), "a rampart surrounds the town")
	var cat: Rect2 = TOWN.CATHEDRAL
	check(not ray(g, Vector3(cat.get_center().x, 6, cat.position.y - 4), Vector3(cat.get_center().x, 6, cat.get_center().y)).is_empty(), "the cathedral stands south-east of the square")
	check(not ray(g, Vector3(cat.position.x + 3, 40, cat.position.y + 3), Vector3(cat.position.x + 3, 20, cat.position.y + 3)).is_empty() or not ray(g, Vector3(cat.position.x + 3, 24, cat.position.y - 2), Vector3(cat.position.x + 3, 24, cat.position.y + 3)).is_empty(), "its bell tower rises above the roofs")
	# v10 : ville refaite (rempart haut à tours, trois portes, champs défrichés autour).
	check(not ray(g, Vector3(C.x + 10, 6.8, -HALF_T - 3), Vector3(C.x + 10, 6.8, -HALF_T + 3)).is_empty(), "the rampart stands 7 m high")
	check(ray(g, Vector3(178, 1.2, -38), Vector3(178, 1.2, -60)).is_empty() and ray(g, Vector3(178, 1.2, 38), Vector3(178, 1.2, 60)).is_empty(), "north and south gates open on the middle street")
	check(not ray(g, Vector3(C.x + 36, 1.2, 0.5), Vector3(C.x + 56, 1.2, 0.5)).is_empty(), "the east street end is walled, no more gaps")
	var stumps := 0
	for k in 16:
		var a := TAU * k / 16.0
		var q := C + Vector3(cos(a), 0, sin(a)) * 58.0
		if not ray(g, q + Vector3(0, 1.5, 0), q + Vector3(3, 1.5, 0)).is_empty():
			stumps += 1
	check(stumps <= 3, "fields around the walls, no forest against them (%d hits)" % stumps)
	var houses := 0
	for x in [C.x - 25.0, C.x - 38.0, C.x + 15.0, C.x + 38.0]:
		for z in [-38.0, -22.0]:
			if not ray(g, Vector3(x, 3, -30), Vector3(x, 3, z)).is_empty():
				houses += 1
	check(houses >= 5, "town houses line the north street on both sides (%d / 8)" % houses)
	check(ray(g, Vector3(C.x - 40, 1.2, -30), Vector3(C.x + 40, 1.2, -30)).is_empty(), "the north street runs clear across the town")
	var town = g.town
	check(town.list.size() == 22 and town.nodes.size() > 20, "18 citizens and 4 guards on a street graph (%d nodes)" % town.nodes.size())
	g.air.clock = 150.0
	v.update_routine(true)
	g.player.position = C + Vector3(-60, 0.2, 0.5)
	g.player.monster = false
	await physics_frame
	var p0: Vector3 = town.list[3]["pos"]
	for i in 120:
		town.tick(0.1)
	check(town.list[3]["pos"].distance_to(p0) > 4.0, "citizens walk the streets by day")
	var on_street := 0
	for w in town.list:
		var q: Vector3 = w["pos"]
		var best := INF
		for z in TOWN.H_STREETS:
			best = minf(best, absf(q.z - z))
		for x in TOWN.V_STREETS:
			best = minf(best, absf(q.x - x))
		if best < 6.0 or TOWN.PLAZA.grow(2.0).has_point(Vector2(q.x, q.z)):
			on_street += 1
	check(on_street == town.list.size(), "everyone stays on streets and the square (%d / %d)" % [on_street, town.list.size()])
	# Un citadin voit la créature : il fuit en hurlant, les gardes accourent.
	var adele: Dictionary = town.list[0]
	adele["path"] = []
	adele["wait"] = 99.0
	town._put(adele, Vector3(C.x - 20, 0, -30), -PI * 0.5)
	g.player.monster = true
	g.player.position = Vector3(C.x - 12, 0.2, -30)
	await physics_frame
	var alert0: float = g.alert
	for i in 6:
		town._perceive(0.2)
	check(adele["state"] == "flee" and g.alert > alert0, "a citizen who sees the creature flees screaming (%s)" % adele["state"])
	var hunting := 0
	for w in town.list:
		if w["guard"] and w["state"] == "hunt":
			hunting += 1
	check(hunting == 4, "the town guard comes running (%d)" % hunting)
	for i in 40:
		town.tick(0.1)
	check(adele["pos"].distance_to(g.player.global_position) > 12.0, "she runs away from the creature")
	# Un garde la voit : il épaule et tire.
	var morel: Dictionary = town.list[18]
	morel["path"] = []
	morel["reload"] = 0.0
	town._put(morel, Vector3(C.x - 20, 0, 0.5), -PI * 0.5)
	g.player.position = Vector3(C.x - 10, 0.2, 0.5)
	g.hp = g.MAX_HP
	g._hurt_t = 99.0
	await physics_frame
	var shots := 0
	for i in 12:
		town._perceive(0.2)
		if morel["reload"] > 0.0:
			shots += 1
			break
	check(shots == 1, "a guard who sees the creature aims and fires")
	# Mise à mort d'un citadin de dos : corps, sang, bras arraché, jet de sang.
	var bastien: Dictionary = town.list[1]
	bastien["state"] = "walk"
	bastien["path"] = []
	bastien["wait"] = 99.0
	town._put(bastien, Vector3(C.x + 4, 0, 30.5), 0.0)
	g.player.position = Vector3(C.x + 4, 0.2, 31.2)
	await physics_frame
	var limbs0 := 0
	for n in v.get_children():
		if n is RigidBody3D:
			limbs0 += 1
	var hit: Dictionary = v.attack(g.player.global_position)
	check(not hit.is_empty() and hit["name"] == "Bastien Leroy" and bastien["state"] == "dead", "a citizen can be killed from behind")
	var limbs := 0
	for n in v.get_children():
		if n is RigidBody3D:
			limbs += 1
	check(limbs - limbs0 == 2, "an arm and a forearm are torn off and fly (%d)" % (limbs - limbs0))
	var jet := false
	for n in v.get_children():
		if n is CPUParticles3D and n.emitting and n.amount == 70:
			jet = true
	check(jet, "blood spurts from the body in jets")
	check(bastien["model"].gore > 0.9 and bastien["blood"] != null, "body bloodied, pool of blood")
	for w in town.list:
		w["sus"] = 0.0
	g.refresh()
	check(g.ui.objective.contains("dévorer"), "prompt to devour the body")

	# --- Faune, chasse, faim
	check(g.fauna.list.size() >= 50, "%d animals in the wild" % g.fauna.list.size())
	var kinds := {}
	for a in g.fauna.list:
		kinds[a["kind"]] = true
	check(kinds.size() == 6, "deer, does, boars, rabbits, wolves and crows")
	var deer := beast(g, "cerf")
	g.player.position = deer["pos"] + Vector3(60, 0.2, 0)
	await physics_frame
	var d0: Vector3 = deer["pos"]
	deer["state"] = "graze"
	for i in 80:
		g.fauna.tick(0.1)
	check(deer["pos"].distance_to(d0) > 0.5 and deer["state"] == "graze", "a deer grazes and wanders its range")
	g.player.position = deer["pos"] + Vector3(8, 0.2, 0)
	await physics_frame
	var near0: float = deer["pos"].distance_to(g.player.global_position)
	for i in 30:
		g.fauna.tick(0.1)
	check(deer["state"] == "flee" and deer["pos"].distance_to(g.player.global_position) > near0 + 5.0, "it smells the creature and bolts")
	var herd_fled := 0
	for a in g.fauna.list:
		if a["herd"] == deer["herd"] and a["state"] == "flee":
			herd_fled += 1
	check(herd_fled >= 2, "its herd bolts with it (%d)" % herd_fled)
	# Tuer et dévorer : la faim baisse, la vie remonte, le chapitre I s'achève.
	g.story = STORY.new()
	g.story.hunt = g
	g.hunger = 80.0
	g.hp = 40.0
	g.player.position = deer["pos"] + Vector3(0.6, 0.2, 0)
	await physics_frame
	g.action("attack")
	check(deer["state"] == "dead", "Attaquer brings the deer down")
	g.player.position = deer["pos"] + Vector3(0.8, 0.2, 0)
	await physics_frame
	for w in town.list:
		w["sus"] = 0.0
	g.refresh()
	check(g.ui.objective.contains("Carcasse"), "prompt to devour the carcass (%s)" % g.ui.objective)
	g.action("attack")
	check(deer["eaten"] and g.hunger < 40.0 and g.hp > 60.0, "devouring it feeds the creature (faim %d, vie %d)" % [g.hunger, g.hp])
	g._process(0.016)
	g._poll = 0.0
	g._process(0.016)
	check(g.story.chapter == 1, "chapter I ends: the hunger")
	check(g.ui.objective.begins_with("II · Le goût de l'homme"), "chapter II shown on screen")
	# Dévorer le corps du citadin : chapitre II.
	g.player.position = bastien["pos"] + Vector3(0.7, 0.2, 0)
	await physics_frame
	g.action("attack")
	check(bastien.get("eaten", false) and g.story.eaten_men == 1, "devouring a body")
	var guts := 0
	for n in (bastien["blood"] as Node3D).get_children():
		if n is MeshInstance3D and n.mesh is ArrayMesh:   # boyau, côtes, lambeaux
			guts += 1
	check(guts >= 10, "entrails spilled on the ground (%d)" % guts)
	g._poll = 0.0
	g._process(0.016)
	check(g.story.chapter == 2, "chapter II ends")
	# Faim pleine : la vie s'use.
	g.hunger = 100.0
	g.hp = 50.0
	g._feed_tick(2.0)
	check(g.hp < 50.0, "starving wears the creature down")
	# Blessée, elle laisse une traînée de sang.
	g.hp = 30.0
	g.player.velocity = Vector3(3, 0, 0)
	g._drip_t = 0.0
	var drips0: int = g._drips.size()
	g._feed_tick(0.1)
	check(g._drips.size() == drips0 + 1, "a wounded creature leaves a blood trail")
	g.player.velocity = Vector3.ZERO
	# Les loups chassent la créature la nuit.
	g.air.clock = 60.0
	v.update_routine(true)
	var wolf := beast(g, "loup")
	g.player.position = wolf["pos"] + Vector3(10, 0.2, 0)
	g.hp = g.MAX_HP
	await physics_frame
	for i in 50:
		g.fauna.tick(0.1)
	check(wolf["state"] == "hunt" and g.hp < g.MAX_HP, "at night wolves hunt and bite the creature (vie %d)" % g.hp)
	# Un sanglier acculé charge.
	var boar := beast(g, "sanglier")
	g.player.position = boar["pos"] + Vector3(2.0, 0.2, 0)
	g.hp = g.MAX_HP
	await physics_frame
	for i in 25:
		g.fauna.tick(0.1)
	check(g.hp < g.MAX_HP and g.hp >= g.MAX_HP - g.fauna.CHARGE - 1.0, "a cornered boar charges once, then backs off (vie %d)" % g.hp)
	# Les corbeaux s'envolent.
	var crow := beast(g, "corbeau")
	g.player.position = crow["pos"] + Vector3(4, 0.2, 0)
	await physics_frame
	for i in 10:
		g.fauna.tick(0.1)
	check(crow["state"] == "fly" and crow["pos"].y > 1.0, "crows take flight")
	# Au matin, la forêt se repeuple.
	g.fauna.dawn()
	check(deer["state"] == "graze" and not deer["eaten"], "at dawn the dead deer is replaced")

	# --- Campagne : du registre à la fin
	g.story.chapter = 2
	for pg in g.lore.PAGES.slice(0, 4):
		g.lore.found[pg[0]] = true
	g._poll = 0.0
	g._process(0.016)
	check(g.story.chapter == 3, "chapter III: four pages")
	for w in town.list.slice(2, 4):
		w["state"] = "dead"
	g._poll = 0.0
	g._process(0.016)
	check(g.story.chapter == 4, "chapter IV: three dead in Saint-Gral")
	for w in g.hunters.list:
		w["state"] = "dead"
	g._poll = 0.0
	g._process(0.016)
	check(g.story.chapter == 5, "chapter V: the Order is broken")
	for pg in g.lore.PAGES:
		g.lore.found[pg[0]] = true
	g.air.clock = 60.0
	v.update_routine(true)
	g.player.position = WORLD.ZONES["Fosse du Noyé"][0] + Vector3(2, 0.2, 2)
	await physics_frame
	g._poll = 0.0
	g._process(0.016)
	check(g.story.finished and g.ui.page == "ending" and g.ui.end_title == STORY.ENDING_TITLE, "chapter VI: the drowned giant lies down, the story ends")
	g.ui.dispatch("play")
	g.refresh()
	check(g.story.chapter == 6 and g.ui.objective.begins_with("VII"), "act two opens after the giant lies down")
	for e in g.lore.ECHOES:
		g.lore.echoes[e[0]] = true
	g.air.clock = 60.0
	v.update_routine(true)
	g.player.position = WORLD.ZONES["Maison du Passeur"][0] + Vector3(0.5, 0.2, 0.5)
	await physics_frame
	g._poll = 0.0
	g._process(0.016)
	check(g.ui.page == "ending" and g.ui.end_title == STORY.LAST_TITLE, "chapter VIII: the ferryman gets his name back")
	g.ui.dispatch("play")
	g.refresh()
	check(g.ui.objective.begins_with("Épilogue"), "free hunt after the ending")
	# Sauvegarde : chapitre, faim, morts de la ville.
	g.hunger = 42.0
	check(g.save_game(), "save the wild hunt")
	g.ready_to_save = false
	root.remove_child(g)
	g.free()
	g = HUNT.new()
	root.add_child(g)
	for i in 3:
		await physics_frame
	check(g.story.finished and g.story.chapter == STORY.CHAPTERS.size(), "story progress restored")
	check(g.lore.echoes.size() == g.lore.ECHOES.size(), "echoes restored")
	check(is_equal_approx(g.hunger, 42.0), "hunger restored")
	check(g.town.list[1]["state"] == "dead" and g.town.list[2]["state"] == "dead", "Saint-Gral's dead stay dead")
	g.ready_to_save = false
	wipe()
	print("wild checks %d, failures %d" % [checks, failures])
	quit(1 if failures else 0)
