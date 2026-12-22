extends SceneTree
## Manoir vivant et six créatures (Claude Inter, 2026-12-06).
## XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s tests/inter/manor_test.gd
const HUNT = preload("res://hunt/hunt.gd")
const MANOR = preload("res://hunt/manor.gd")
const Avatar = preload("res://models.gd")
const WORLD = preload("res://world.gd")
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("manor: " + msg)

func _initialize() -> void:
	run.call_deferred()

func wipe() -> void:
	for s in 2:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(HUNT.FILE + str(s)))

func family(v) -> Array:
	var out := []
	for r in v.residents:
		if r.has("manor"):
			out.append(r)
	return out

func simulate(v, seconds: float) -> void:
	## Fait vivre le manoir sans attendre : pas de 0,1 s (marche, activités, perception).
	var n := int(seconds / 0.1)
	for i in n:
		v._process(0.1)

func walk_to(v, r: Dictionary, spot: String, limit := 80.0) -> bool:
	## Envoie un habitant à une activité et le fait marcher jusqu'à ce qu'il y soit.
	var m = v.manor
	r["wait"] = 0.0
	m._go(r, spot, r.get("speed", MANOR.WALK))
	var t := 0.0
	while t < limit:
		r["wait"] = maxf(r["wait"], 50.0) if r["path"].is_empty() and r["act"] == spot else r["wait"]
		v._process(0.1)
		t += 0.1
		if r["path"].is_empty() and r["act"] == spot:
			return true
	return false

func hold_w(g, frames: int, track_min := false) -> float:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	var best := INF if track_min else -INF
	for i in frames:
		await physics_frame
		var y: float = g.player.global_position.y
		best = minf(best, y) if track_min else maxf(best, y)
	key.pressed = false
	Input.parse_input_event(key)
	await physics_frame
	return best

func run() -> void:
	wipe()
	var g = HUNT.new()
	root.add_child(g)
	paused = false
	g.ui.show_page("play")
	for i in 3:
		await physics_frame
	var v = g.village
	var m = g.manor
	# La créature reste loin : personne ne la voit pendant qu'on observe la maison.
	g.player.position = Vector3(-45, 0.2, -45)
	await physics_frame

	# --- Bâtiment
	var fam := family(v)
	check(fam.size() == 6 and v.frames.size() == 17, "6 residents in the manor, 17 houses (%d)" % fam.size())
	check(v.house_name(16) == "LE MANOIR" and fam[0]["name"] == "Armand" and fam[5]["name"] == "Berthe", "manor name and family names")
	check(m.box_count() > 350, "richly furnished manor (%d pieces)" % m.box_count())
	check(m.lights.size() == 3, "three inner lights")
	check(v.inside(MANOR.FRAME * Vector3(4, 1, -5)) == 16 and v.inside(MANOR.FRAME * Vector3(-6, 4, 2)) == 16, "inside() knows the manor, both floors")
	check(v.inside(MANOR.FRAME * Vector3(0, 0, 6)) == -1, "outside the front door is not inside")
	var space = g.get_world_3d().direct_space_state
	var hit_floor = space.intersect_ray(PhysicsRayQueryParameters3D.create(MANOR.FRAME * Vector3(-5, 5.5, 0.5), MANOR.FRAME * Vector3(-5, 0.5, 0.5)))
	check(not hit_floor.is_empty() and absf(hit_floor.position.y - MANOR.FLOOR) < 0.05, "upper floor at %.1f m" % MANOR.FLOOR)
	var hit_stair = space.intersect_ray(PhysicsRayQueryParameters3D.create(MANOR.FRAME * Vector3(1.8, 6.0, -0.5), MANOR.FRAME * Vector3(1.8, -1.0, -0.5)))
	check(not hit_stair.is_empty() and absf(hit_stair.position.y - MANOR.FLOOR * 0.5) < 0.15, "stair ramp under the middle step (%.2f)" % (hit_stair.position.y if not hit_stair.is_empty() else -1.0))
	var hole = space.intersect_ray(PhysicsRayQueryParameters3D.create(MANOR.FRAME * Vector3(1.8, 5.5, 1.2), MANOR.FRAME * Vector3(1.8, 3.0, 1.2)))
	check(hole.is_empty() or hole.position.y < MANOR.FLOOR - 0.3, "stairwell open in the upper floor")
	var path: Array = m.route("kitchen", "bain")
	check("stair_lo" in path and "stair_top" in path, "kitchen to bathroom goes up the stairs")
	for k in MANOR.SPOTS:
		check(MANOR.NODES.has(MANOR.SPOTS[k][3]), "spot %s has a hub" % k)

	# --- La créature monte l'escalier (touche W tenue, vue tournée vers le haut des marches).
	g.player.capsule.radius = g.player.BEAST_RADIUS
	g.player.position = MANOR.FRAME * Vector3(1.8, 0.2, 3.3)
	g.player.velocity = Vector3.ZERO
	g.player.yaw = PI
	g.player._look_yaw = PI
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	var top := 0.0
	for i in 150:
		await physics_frame
		top = maxf(top, g.player.global_position.y)
	key.pressed = false
	Input.parse_input_event(key)
	check(top > MANOR.FLOOR - 0.1, "the creature climbs the stairs (reached %.2f m)" % top)
	g.player.position = Vector3(-45, 0.2, -45)
	g.player.velocity = Vector3.ZERO
	await physics_frame
	# Ils l'ont peut-être vue passer : on repart d'un village calme pour observer la vie de la maison.
	g.alert = 0.0
	v.alert = 0.0
	v.reset()

	# --- Soirée : ils vivent, bougent, changent d'activité
	g.air.clock = 2.0
	v.update_routine(true)
	var start := []
	for r in fam:
		start.append(r["pos"])
	var acts := {}
	var floors := {}
	var walked := 0
	for step in 40:
		simulate(v, 1.0)
		for r in fam:
			acts[r["act"]] = true
			floors[roundi(r["lp"].y)] = true
			if not r["path"].is_empty():
				walked += 1
	var moved := 0
	for i in fam.size():
		if fam[i]["pos"].distance_to(start[i]) > 0.5:
			moved += 1
	check(moved >= 3, "residents move around the house (%d moved)" % moved)
	check(acts.size() >= 6, "varied activities in 40 s (%d)" % acts.size())
	check(floors.has(0) and floors.has(3), "life on both floors")
	check(walked > 10, "seen walking")
	var seated := false
	for r in fam:
		if r["path"].is_empty() and MANOR.SPOTS[r["act"]][2] == "sit" and r["model"].sitting > 0.9:
			seated = true
	for k in 15:   # observé toutes les 2 s, pas seulement au dernier instant
		simulate(v, 2.0)
		for r in fam:
			if r["path"].is_empty() and MANOR.SPOTS[r["act"]][2] == "sit" and r["model"].sitting > 0.9:
				seated = true
	check(seated, "someone sits down (sofa, piano, rocking chair...)")
	# --- Dîner : toute la famille se retrouve à table
	g.air.clock = 12.5
	for r in fam:
		r["wait"] = 0.0
	simulate(v, 9.0)
	g.air.clock = 13.0
	simulate(v, 25.0)
	var at_table := 0
	for r in fam:
		if r["act"].begins_with("diner") and r["path"].is_empty():
			at_table += 1
	check(at_table >= 5, "dinner gathers the family (%d at the table)" % at_table)
	check(m.doing(fam[0]) in ["dîne", "marche"], "prompt text follows the activity (%s)" % m.doing(fam[0]))

	# --- Nuit : chacun dans son lit, à l'étage ou dans la bibliothèque
	g.air.clock = 60.0
	v.update_routine(true)
	var in_bed := 0
	for r in fam:
		var b: Array = MANOR.BEDS[r["slot"]]
		if r["state"] == "sleep" and r["model"].global_position.y > b[2]:
			in_bed += 1
	check(in_bed == 6, "night: six asleep in their own beds (%d)" % in_bed)
	# Mise à mort à l'étage : le corps reste sur le lit, le sang à l'étage.
	var odile: Dictionary = fam[4]
	g.player.position = odile["model"].global_position + Vector3(0.4, 0, 0)
	g.player.position.y = MANOR.FLOOR + 0.2
	await physics_frame
	var res: Dictionary = v.attack(g.player.global_position)
	check(not res.is_empty() and res["name"] == "Odile" and odile["state"] == "dead", "kill upstairs in bed")
	check(odile["pos"].y > MANOR.FLOOR + 0.4, "body stays on the bed upstairs (%.2f)" % odile["pos"].y)
	var drop_y: float = odile["blood"].get_child(1).position.y
	check(drop_y > MANOR.FLOOR, "blood splatter on the upper floor (%.2f)" % drop_y)
	# Réveil : un bruit tire les dormeurs du lit, ils se lèvent et marchent.
	var lucien: Dictionary = fam[2]
	v.noise(lucien["pos"], 1.0)
	check(lucien["state"] == "home" and lucien["act"] != "lit", "woken up, out of bed")
	simulate(v, 4.0)
	check(not lucien["path"].is_empty() or lucien["lp"].distance_to(m._bedside(2)) > 0.3 or lucien["wait"] > 0.0, "walks away from the bed")
	# Alerte : il court se cacher.
	v.scream(lucien)
	check(lucien["state"] == "alert" and lucien["speed"] == MANOR.RUN and lucien["act"] == MANOR.HIDE[2][0], "seen: runs to hide (%s)" % lucien["act"])

	# --- Cave et grenier (demande du 2026-12-06)
	v.reset()
	g.alert = 0.0
	v.alert = 0.0
	g.air.clock = 30.0
	v.update_routine(true)
	var cellar_floor = space.intersect_ray(PhysicsRayQueryParameters3D.create(MANOR.FRAME * Vector3(-5, -0.5, -5), MANOR.FRAME * Vector3(-5, -4.0, -5)))
	check(not cellar_floor.is_empty() and absf(cellar_floor.position.y - MANOR.CELLAR) < 0.05, "cellar floor at %.1f m" % MANOR.CELLAR)
	var attic_floor = space.intersect_ray(PhysicsRayQueryParameters3D.create(MANOR.FRAME * Vector3(4, MANOR.ATTIC + 1.5, -2), MANOR.FRAME * Vector3(4, MANOR.TOP - 0.5, -2)))
	check(not attic_floor.is_empty() and absf(attic_floor.position.y - MANOR.ATTIC) < 0.05, "attic floor at %.1f m" % MANOR.ATTIC)
	var roof_up = space.intersect_ray(PhysicsRayQueryParameters3D.create(MANOR.FRAME * Vector3(-3, MANOR.ATTIC + 0.1, -2), MANOR.FRAME * Vector3(-3, MANOR.ATTIC + 8.0, -2)))
	check(not roof_up.is_empty() and roof_up.position.y - MANOR.ATTIC > 2.5, "standing room under the attic roof (%.1f m)" % (roof_up.position.y - MANOR.ATTIC if not roof_up.is_empty() else 0.0))
	var well = space.intersect_ray(PhysicsRayQueryParameters3D.create(MANOR.FRAME * Vector3(1.4, 0.5, -7.15), MANOR.FRAME * Vector3(1.4, -3.5, -7.15)))
	check(not well.is_empty() and well.position.y < -1.5 and well.position.y > MANOR.CELLAR, "cellar stairwell open, ramp below (%.2f)" % (well.position.y if not well.is_empty() else 9.0))
	for c in [Vector3(-7.75, 0, -7.75), Vector3(7.75, 0, -3.0)]:
		var wc: Vector3 = MANOR.FRAME * c
		check(WORLD.CELLAR_HOLE.has_point(Vector2(wc.x, wc.z)), "terrain hollowed under the cellar corner %s" % c)
	for c in [Vector3(MANOR.CELLAR_WELL[0], 0, MANOR.CELLAR_WELL[2]), Vector3(MANOR.CELLAR_WELL[1], 0, MANOR.CELLAR_WELL[3])]:
		var wc: Vector3 = MANOR.FRAME * c
		var r2: Rect2 = WORLD.CELLAR_STAIR
		check(r2.grow(0.06).has_point(Vector2(wc.x, wc.z)), "painted ground stops over the cellar stairs %s" % c)
	check("cave_hi" in m.route("salon", "cave") and "grenier_hi" in m.route("salon", "grenier"), "routes reach the cellar and the attic")
	# La créature descend à la cave puis monte au grenier (touche W, vue vers l'est du manoir = ouest du monde).
	g.player.capsule.radius = g.player.BEAST_RADIUS
	g.player.position = MANOR.FRAME * Vector3(-1.8, 0.2, -7.15)
	g.player.velocity = Vector3.ZERO
	g.player.yaw = PI * 0.5
	g.player._look_yaw = PI * 0.5
	await physics_frame
	var low: float = await hold_w(g, 160, true)
	check(low < MANOR.CELLAR + 0.3, "the creature walks down into the cellar (%.2f m)" % low)
	for i in 3:
		await physics_frame
	m._process(0.016)
	check(m.level == "cave" and m.cellar_light.visible and not m.lights[0].visible, "only the cellar bulb is lit while the camera is down there (%s)" % m.level)
	g.player.position = MANOR.FRAME * Vector3(-1.8, MANOR.FLOOR + 0.2, -7.15)
	g.player.velocity = Vector3.ZERO
	await physics_frame
	var high: float = await hold_w(g, 170)
	check(high > MANOR.ATTIC - 0.1, "the creature climbs into the attic (%.2f m)" % high)
	m._process(0.016)
	check(m.level == "grenier" and m.attic_light.visible, "attic candle lit when the camera is up there")
	g.player.position = Vector3(-45, 0.2, -45)
	g.player.velocity = Vector3.ZERO
	await physics_frame
	m._process(0.016)
	check(m.level == "" and not m.cellar_light.visible and not m.attic_light.visible, "cellar and attic lights off from outside")
	# Saut : la créature décolle, retombe, et l'atterrissage est signalé.
	g.set_species(0)
	var landings := [0]
	g.player.landed.connect(func(_impact): landings[0] += 1)
	for i in 10:
		await physics_frame
	var ground_y: float = g.player.global_position.y
	g.action("jump")
	var peak := ground_y
	for i in 70:
		await physics_frame
		peak = maxf(peak, g.player.global_position.y)
	check(peak - ground_y > 1.0, "jump height %.2f m" % (peak - ground_y))
	check(landings[0] >= 1 and g.player.is_on_floor(), "landing reported")
	g.player.monster = false
	g.action("jump")
	peak = g.player.global_position.y
	for i in 60:
		await physics_frame
		peak = maxf(peak, g.player.global_position.y)
	check(peak - ground_y > 0.5 and peak - ground_y < 1.0, "the human jumps lower (%.2f m)" % (peak - ground_y))
	g.player.monster = true
	g.ui.show_page("play")
	var ids := []
	for b in g.ui.buttons:
		ids.append(b.get_meta("id"))
	check("jump" in ids and ids.size() >= 7, "HUD has a Sauter button (%s)" % str(ids))
	# Vivre et mourir en bas et en haut.
	var berthe: Dictionary = fam[5]
	var lucien2: Dictionary = fam[2]
	var armand: Dictionary = fam[0]
	check(walk_to(v, lucien2, "malle"), "Lucien goes up to the attic trunk")
	check(lucien2["lp"].y > MANOR.ATTIC - 0.05 and m.doing(lucien2) == "fouille une vieille malle", "attic activity")
	var hit2: Dictionary = v.attack(lucien2["pos"] + Vector3(0.5, 0, 0))
	check(not hit2.is_empty() and lucien2["state"] == "dead" and absf(lucien2["pos"].y - MANOR.ATTIC) < 0.05, "kill in the attic, body on the attic floor (%.2f)" % lucien2["pos"].y)
	check(absf(lucien2["blood"].get_child(1).position.y - MANOR.ATTIC - 0.03) < 0.01, "blood on the attic boards")
	check(walk_to(v, berthe, "vin"), "Berthe goes down to the wine racks")
	check(berthe["lp"].y < MANOR.CELLAR + 0.05 and m.doing(berthe) == "choisit une bouteille", "cellar activity")
	var hit3: Dictionary = v.attack(berthe["pos"] + Vector3(0.5, 0, 0))
	check(not hit3.is_empty() and berthe["state"] == "dead" and absf(berthe["pos"].y - MANOR.CELLAR) < 0.05, "kill in the cellar, body on the cellar floor (%.2f)" % berthe["pos"].y)
	check(absf(berthe["blood"].get_child(1).position.y - MANOR.CELLAR - 0.03) < 0.01, "blood on the cellar floor")
	# Logique : qui descend à la cave trouve le corps et donne l'alerte.
	var found := [-1]
	v.discovered.connect(func(_by, body): found[0] = body)
	armand["state"] = "home"
	walk_to(v, armand, "vin", 60.0)
	for i in 10:
		v._process(0.1)
	check(berthe["found"] and found[0] == berthe["id"] and armand["state"] == "alert", "Armand finds Berthe's body and screams")
	# Pause : changer de créature sans revenir au titre.
	var before: int = g.species
	g.ui.show_page("pause")
	ids.clear()
	for b in g.ui.buttons:
		ids.append(b.get_meta("id"))
	check("creature" in ids, "pause menu offers the next creature")
	g.ui.dispatch("creature")
	check(g.species == (before + 1) % 6 and g.ui.page == "pause", "creature changed from the pause menu")
	g.ui.show_page("play")
	# Épouvante : sons synthétisés, nuits plus sombres.
	var dread = g.dread
	for i in 600:
		if not dread.bank.is_empty():
			break
		await process_frame
	check(dread.bank.size() == 15 and dread.bank.has("roar") and dread.bank.has("shot") and dread.bank.has("owl"), "fifteen horror and forest sounds synthesized (%d)" % dread.bank.size())
	var safe := true
	for k in dread.bank:
		var wav: AudioStreamWAV = dread.bank[k]
		if wav.data.size() < 1000 or (wav.loop_mode != AudioStreamWAV.LOOP_DISABLED and wav.loop_end + 1 > wav.data.size() / 2 - 1):
			safe = false
	check(safe, "horror sounds padded, loop end inside the buffer (CRASH-001)")
	g.air.clock = 70.0
	g.air.dread = 0.0
	g.air._illuminate()
	var plain: float = g.air.env.ambient_light_energy
	g.air.dread = 1.0
	g.air._illuminate()
	check(g.air.env.ambient_light_energy < plain * 0.95, "horror nights are darker (%.2f vs %.2f)" % [g.air.env.ambient_light_energy, plain])

	# --- Les six créatures
	var tris := {}
	for k in Avatar.SPECIES.size():
		g.set_species(k)
		var mesh: Mesh = g.player.model.forms[1].mesh
		tris[mesh.get_rid()] = true
		check(is_equal_approx(v.reach, Avatar.SPECIES[k]["reach"]), "%s: attack reach" % Avatar.SPECIES[k]["name"])
		var mat: ShaderMaterial = g.player.model.forms[1].material_override
		check(mat.get_shader_parameter("rig") == Avatar.SPECIES[k]["rig"], "%s: animation rig" % Avatar.SPECIES[k]["name"])
	check(tris.size() == Avatar.SPECIES.size() and tris.size() == 8, "eight different creature meshes (%d)" % tris.size())
	g.set_species(3)
	g.ui.show_page("title")
	g.ui.dispatch("creature")
	check(g.species == 4 and g.player.species == 4 and g.ui.texts["creature"].ends_with("L'Écorché"), "title button cycles the creature")
	g.ui.show_page("play")
	check(g.save_game(), "save with creature")
	g.ready_to_save = false
	root.remove_child(g)
	g.free()
	g = HUNT.new()
	root.add_child(g)
	for i in 3:
		await physics_frame
	check(g.species == 4 and g.player.model.species == 4, "creature restored from the save")
	check(g.village.alive() == 32, "cellar and attic deaths restored (%d alive)" % g.village.alive())
	var low_body: Dictionary = g.village.residents[berthe["id"]]
	var high_body: Dictionary = g.village.residents[lucien2["id"]]
	check(low_body["state"] == "dead" and low_body["pos"].y < -2.0 and high_body["pos"].y > MANOR.ATTIC - 0.1, "bodies restored in the cellar and the attic")
	g.ready_to_save = false
	wipe()
	print("manor checks %d, failures %d" % [checks, failures])
	quit(1 if failures else 0)
