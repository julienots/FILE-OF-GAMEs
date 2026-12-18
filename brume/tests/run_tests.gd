extends Node
## Headless test suite. Run: godot --headless --path . res://tests/run_tests.tscn
var fails := 0
var passes := 0

func ok(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
	else:
		fails += 1
		printerr("FAIL: ", msg)

func _ready() -> void:
	await get_tree().process_frame
	test_waves()
	var world: Node3D = load("res://scripts/world.gd").new()
	add_child(world)
	world.build(0)
	test_world(world)
	test_boat_open_sea(world)
	test_boat_collisions(world)
	test_save()
	test_story()
	test_economy()
	test_save_v2()
	test_fleet(world)
	test_zones(world)
	test_shark(world)
	test_squid(world)
	test_weapons(world)
	test_salvage(world)
	test_ui()
	print("TESTS: %d passed, %d failed" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)

func test_waves() -> void:
	Ocean.set_storm(0.0)
	var maxerr := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i in 300:
		var x := rng.randf_range(-1500, 1500)
		var z := rng.randf_range(-1500, 1500)
		var t := rng.randf_range(0, 600)
		Ocean.time = t
		var h := Ocean.height(x, z)
		# periodicity of the 600 s loop
		var d1 := Ocean.displacement(x, z, t)
		var d2 := Ocean.displacement(x, z, t + 600.0)
		ok(d1.distance_to(d2) < 0.002, "wave field loops every 600 s")
		# inverse lookup: find rest point and check it lands on (x, z)
		var px := x
		var pz := z
		for _k in 4:
			var d := Ocean.displacement(px, pz)
			px = x - d.x
			pz = z - d.z
		var dd := Ocean.displacement(px, pz)
		maxerr = maxf(maxerr, Vector2(px + dd.x - x, pz + dd.z - z).length())
		ok(is_finite(h) and absf(h) < 3.0, "calm height bounded")
	ok(maxerr < 0.05, "height inversion converges (max err %.4f m)" % maxerr)
	Ocean.set_storm(1.0)
	var hmax := 0.0
	for i in 200:
		Ocean.time = i * 2.7
		hmax = maxf(hmax, absf(Ocean.height(i * 13.0, -i * 7.0)))
	ok(hmax > 1.0 and hmax < 6.0, "storm waves noticeably bigger but bounded (%.2f)" % hmax)
	Ocean.set_storm(0.0)

func test_world(world: Node3D) -> void:
	for id in ["vesper", "sterne", "corbeaux", "kerhaven", "recif", "veuve", "oeil"]:
		ok(world.docks.has(id), "dock exists: " + id)
		if world.docks.has(id):
			var p: Vector3 = world.docks[id]["pos"]
			ok(Terrain.height(p.x, p.z) < -1.2, "berth in deep enough water: %s (%.1f)" % [id, Terrain.height(p.x, p.z)])
			ok(Vector2(p.x, p.z).length() < 1450.0, "berth inside world limit: " + id)
	for id in ["sterne", "corbeaux", "kerhaven", "recif", "veuve", "oeil"]:
		ok(world.lighthouses.has(id), "lighthouse exists: " + id)
		if world.lighthouses.has(id) and world.docks.has(id):
			var lp: Vector3 = world.lighthouses[id].global_position
			ok(lp.y > 1.0, "lighthouse above sea: " + id)
			ok(Vector2(lp.x - world.docks[id]["pos"].x, lp.z - world.docks[id]["pos"].z).length() < 140.0, "lighthouse near its dock: " + id)
	for b in world.bottle_nodes:
		ok(Terrain.height(b.rest.x, b.rest.z) < -4.0, "bottle %d in open water" % b.index)

func _make_boat(world: Node3D) -> Boat:
	var boat := Boat.new()
	ok(boat != null, "boat instantiates")
	boat.world = world
	add_child(boat)
	return boat

func _assert_sane(boat: Boat, label: String) -> bool:
	var p := boat.global_position
	var wh := Ocean.height(p.x, p.z)
	if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)):
		ok(false, label + ": non-finite position")
		return false
	if absf(p.y - wh) > 1.6:
		ok(false, label + ": boat left the water surface (%.2f vs %.2f)" % [p.y, wh])
		return false
	if Terrain.height(p.x, p.z) > -0.2:
		ok(false, label + ": boat centre inside land at %s" % p)
		return false
	return true

func test_boat_open_sea(world: Node3D) -> void:
	var boat := _make_boat(world)
	boat.place(Vector3(-300, 0, 600), 0.4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var sane := true
	var max_speed := 0.0
	for i in 36000: # 10 minutes at 60 Hz
		if i % 300 == 0:
			boat.throttle_input = rng.randf_range(-1.0, 1.0)
			boat.steer_input = rng.randf_range(-1.0, 1.0)
			Ocean.set_storm(clampf(float(i) / 18000.0, 0.0, 1.0))
		Ocean.advance(1.0 / 60.0)
		boat.simulate(1.0 / 60.0)
		max_speed = maxf(max_speed, boat.speed)
		if i % 30 == 0 and not _assert_sane(boat, "open sea"):
			sane = false
			break
	ok(sane, "10 min random sailing incl. storm stays sane")
	ok(max_speed > 5.0 and max_speed < 12.0, "top speed realistic (%.1f m/s)" % max_speed)
	ok(absf(boat.pitch) < 0.6 and absf(boat.roll) < 0.6, "attitude bounded")
	# straight-line acceleration / turning
	Ocean.set_storm(0.0)
	boat.place(Vector3(-300, 0, 600), 0.0)
	boat.throttle_input = 1.0
	boat.steer_input = 0.0
	for i in 900:
		Ocean.advance(1.0 / 60.0)
		boat.simulate(1.0 / 60.0)
	var v := boat.speed
	ok(v > 6.0, "reaches cruising speed in 15 s (%.1f)" % v)
	var y0 := boat.yaw
	boat.steer_input = 1.0
	for i in 120:
		Ocean.advance(1.0 / 60.0)
		boat.simulate(1.0 / 60.0)
	ok(wrapf(boat.yaw - y0, -PI, PI) < -0.3, "steering right turns starboard")
	boat.throttle_input = -1.0
	boat.steer_input = 0.0
	for i in 900:
		Ocean.advance(1.0 / 60.0)
		boat.simulate(1.0 / 60.0)
	ok(boat.vel.dot(boat.forward()) < 0.0, "reverse works")
	boat.queue_free()

func test_boat_collisions(world: Node3D) -> void:
	var boat := _make_boat(world)
	var penetrations := 0
	var stuck := 0
	for isl in Terrain.ISLANDS:
		var c: Vector2 = isl["pos"]
		for a in [0.0, 1.6, 3.3, 4.8]:
			var start := c + Vector2(cos(a), sin(a)) * (float(isl["r"]) * 1.6 + 30.0)
			if Terrain.height(start.x, start.y) > -2.0:
				continue
			var yaw := atan2(c.x - start.x, c.y - start.y)
			boat.place(Vector3(start.x, 0, start.y), yaw)
			boat.throttle_input = 1.0
			boat.steer_input = 0.15
			for i in 3600:
				Ocean.advance(1.0 / 60.0)
				boat.simulate(1.0 / 60.0)
				var p := boat.global_position
				if Terrain.height(p.x, p.z) > -0.2:
					penetrations += 1
					break
			# then reverse out: must be able to leave
			boat.throttle_input = -1.0
			boat.steer_input = 0.0
			var before := boat.global_position
			for i in 600:
				Ocean.advance(1.0 / 60.0)
				boat.simulate(1.0 / 60.0)
			if boat.global_position.distance_to(before) < 2.0:
				stuck += 1
	ok(penetrations == 0, "boat never enters land (%d penetrations)" % penetrations)
	ok(stuck == 0, "boat can always reverse off a coast (%d stuck)" % stuck)
	boat.queue_free()

func test_save() -> void:
	Game.reset_state()
	Game.state["lit"] = ["sterne", "veuve"]
	Game.state["bottles"] = [1, 4]
	Game.state["boat"] = {"x": 12.5, "z": -40.0, "yaw": 1.0, "docked_at": ""}
	ok(Game.save_game(), "save writes")
	Game.reset_state()
	ok(Game.load_game(), "load reads")
	ok(Game.lit_count() == 2 and Game.is_lit("veuve"), "lit persisted")
	ok((Game.state["bottles"] as Array).has(4), "bottles persisted")
	ok(absf(float(Game.state["boat"]["x"]) - 12.5) < 0.01, "boat position persisted")
	# corrupted save
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	ok(not Game.load_game(), "corrupt save rejected")
	# hostile values
	f = FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"lit": ["sterne", "hack", 5], "bottles": [99, -1, 2], "boat": {"x": "nan", "z": 1e30}, "oeil_lit": true}))
	f.close()
	ok(Game.load_game(), "odd save still loads")
	ok(Game.lit_count() == 1 and not Game.state["oeil_lit"], "invalid ids filtered, finale not unlocked")
	ok((Game.state["bottles"] as Array) == [2], "bottle indices sanitised")
	ok(absf(float(Game.state["boat"]["z"])) < 2000.0, "absurd position replaced")
	# app killed between the renames: only the .bak remains -> it must be recovered
	Game.reset_state()
	Game.state["lit"] = ["recif"]
	Game.save_game()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH), ProjectSettings.globalize_path(Game.SAVE_PATH + ".bak"))
	ok(Game.has_save() and Game.load_game() and Game.is_lit("recif"), "backup save recovered")
	f = FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"lit": 7, "bottles": "x", "discovered": {"a": 1}}))
	f.close()
	ok(Game.load_game() and Game.lit_count() == 0, "non-array fields tolerated")
	ok(ProjectSettings.get_setting("application/config/quit_on_go_back") == false, "Android back does not quit")
	Game.delete_save()
	ok(not Game.has_save(), "delete works")
	Game.reset_state()

func test_story() -> void:
	Game.reset_state()
	ok(Game.next_objective() == "sterne", "first objective")
	for id in Game.LIGHTHOUSE_ORDER:
		(Game.state["lit"] as Array).append(id)
		ok(Game.LIGHTHOUSE_TEXT.has(id) and (Game.LIGHTHOUSE_TEXT[id] as Array).size() >= 2, "texts for " + id)
	ok(Game.next_objective() == "oeil", "oeil after five")
	Game.state["oeil_lit"] = true
	ok(Game.next_objective() == "", "nothing after finale")
	ok(Game.BOTTLE_TEXTS.size() == 10, "10 bottle texts")
	Game.reset_state()

# ------------------------------------------------------------------ 1.1 Profondeurs
func test_economy() -> void:
	Game.reset_state()
	ok(Game.coins() == 0 and Game.active_boat() == "sterne" and Game.owns("sterne"), "start: no crowns, the Sterne")
	ok(not Game.buy_boat("dogue"), "cannot buy without crowns")
	ok(not Game.spend(1) and Game.coins() == 0, "never negative")
	Game.add_coins(500)
	ok(Game.buy_boat("goeland") and Game.coins() == 50 and Game.active_boat() == "goeland", "buy the Goéland")
	ok(not Game.buy_boat("goeland"), "cannot buy twice")
	ok(not Game.buy_boat("nope"), "unknown boat refused")
	ok(Game.select_boat("sterne") and Game.active_boat() == "sterne", "switch back to an owned boat")
	ok(not Game.select_boat("vigie"), "cannot take a boat not owned")
	Game.add_coins(10000)
	var c0 := Game.coins()
	var cost := Game.upgrade_cost("sterne", "engine")
	var sp0 := Game.boat_speed_mul("sterne")
	ok(Game.buy_upgrade("sterne", "engine") and Game.coins() == c0 - cost, "engine upgrade bought")
	ok(Game.boat_speed_mul("sterne") > sp0, "engine upgrade adds speed")
	var hp0 := Game.boat_max_hp("sterne")
	Game.buy_upgrade("sterne", "hull")
	ok(Game.boat_max_hp("sterne") > hp0 and absf(Game.hull_hp("sterne") - Game.boat_max_hp("sterne")) < 0.01, "hull upgrade raises max and current HP")
	for i in 5:
		Game.buy_upgrade("sterne", "light")
	ok(Game.upgrade_level("sterne", "light") == Game.UPGRADE_MAX and Game.upgrade_cost("sterne", "light") == -1, "upgrades capped at level 3")
	ok(not Game.buy_upgrade("vigie", "engine"), "cannot upgrade a boat not owned")
	ok(not Game.damage_hull(30.0) and Game.hull_hp() < Game.boat_max_hp("sterne"), "damage lowers the hull")
	var rc := Game.repair_cost()
	var c1 := Game.coins()
	ok(rc > 0 and Game.repair() and Game.coins() == c1 - rc and Game.repair_cost() == 0, "repair costs 1 crown per point")
	ok(Game.damage_hull(99999.0), "hull breaks at 0")
	var c2 := Game.coins()
	var lost := Game.shipwreck_penalty()
	ok(lost == int(floor(c2 * 0.2)) and Game.coins() == c2 - lost and Game.hull_hp() > 0.0, "shipwreck: -20 % purse, hull refloated")
	Game.state["coins"] = Game.MAX_COINS
	Game.add_coins(50)
	ok(Game.coins() == Game.MAX_COINS, "purse capped")
	for id in Game.BOAT_ORDER:
		var d: Dictionary = Game.BOATS[id]
		ok(Game.WEAPONS.has(String(d["weapon"])), "weapon exists for " + id)
	ok(Game.weapon_damage("vigie") > Game.weapon_damage("dogue") and Game.weapon_damage("sterne") == 0.0, "weapon ladder")
	Game.reset_state()

func test_save_v2() -> void:
	Game.reset_state()
	Game.add_coins(1234)
	Game.state["owned"] = ["sterne", "dogue"]
	Game.state["active"] = "dogue"
	Game.state["upgrades"] = {"dogue": {"engine": 2, "weapon": 1}}
	Game.set_hull_hp(100.0, "dogue")
	Game.state["wrecks"] = ["elme"]
	Game.state["bestiary"] = ["shark"]
	ok(Game.save_game(), "v2 save writes")
	Game.reset_state()
	ok(Game.load_game(), "v2 save reads")
	ok(Game.coins() == 1234 and Game.active_boat() == "dogue" and Game.owns("dogue"), "purse and fleet persisted")
	ok(Game.upgrade_level("dogue", "engine") == 2 and Game.upgrade_level("dogue", "weapon") == 1, "upgrades persisted")
	ok(absf(Game.hull_hp("dogue") - 100.0) < 0.01, "hull persisted")
	ok((Game.state["wrecks"] as Array).has("elme") and (Game.state["bestiary"] as Array).has("shark"), "wrecks and bestiary persisted")
	# a v1 save (no 1.1 fields) still loads with defaults
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "intro_done": true, "lit": ["sterne"], "bottles": [0], "boat": {"x": 1.0, "z": 2.0, "yaw": 0.0}}))
	f.close()
	ok(Game.load_game() and Game.coins() == 0 and Game.active_boat() == "sterne" and Game.is_lit("sterne"), "v1 save migrates")
	# hostile v2 values
	f = FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"coins": 1e40, "owned": ["vigie", 3, "x"], "active": "dogue", "upgrades": {"vigie": {"engine": 99, "hull": -5}, "dogue": {"engine": 3}},
		"hull": {"vigie": 1e9, "x": 3}, "wrecks": "no", "bestiary": [1, "shark", "shark"], "stats": {"sharks": -4}}))
	f.close()
	ok(Game.load_game(), "hostile v2 save loads")
	ok(Game.coins() <= Game.MAX_COINS and Game.coins() >= 0, "crowns bounded")
	ok(Game.owns("vigie") and Game.owns("sterne") and not Game.owns("x"), "fleet filtered")
	ok(Game.active_boat() == "sterne", "active boat must be owned")
	ok(Game.upgrade_level("vigie", "engine") == Game.UPGRADE_MAX and Game.upgrade_level("vigie", "hull") == 0, "levels clamped")
	ok(not (Game.state["upgrades"] as Dictionary).has("dogue"), "upgrades of unowned boats dropped")
	ok(Game.hull_hp("vigie") <= Game.boat_max_hp("vigie"), "hull clamped")
	ok((Game.state["bestiary"] as Array) == ["shark"], "bestiary sanitised")
	ok(int(Game.state["stats"]["sharks"]) == 0, "stats clamped")
	Game.delete_save()
	Game.reset_state()

func _run(boat: Boat, n: int, extra := Callable()) -> bool:
	for i in n:
		Ocean.advance(1.0 / 60.0)
		boat.simulate(1.0 / 60.0)
		if extra.is_valid():
			extra.call(i)
		if i % 30 == 0 and not _assert_sane(boat, "fleet " + boat.boat_id):
			return false
	return true

func test_fleet(world: Node3D) -> void:
	var speeds := {}
	for id in Game.BOAT_ORDER:
		Game.reset_state()
		Game.state["owned"] = Game.BOAT_ORDER.duplicate()
		Game.state["active"] = id
		var boat := Boat.new()
		boat.boat_id = id
		boat.world = world
		add_child(boat)
		ok(boat.wheel != null and boat.sailor != null, "%s: wheel and helmsman" % id)
		ok(boat.hs == Game.BOATS[id]["scale"], "%s: hull scale" % id)
		boat.place(Vector3(-300, 0, 600), 0.0)
		boat.throttle_input = 1.0
		_run(boat, 1500)
		speeds[id] = boat.speed
		# storm, random helm, 3 minutes
		Ocean.set_storm(1.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = 9
		var sane := _run(boat, 10800, func(i):
			if i % 240 == 0:
				boat.throttle_input = rng.randf_range(-1.0, 1.0)
				boat.steer_input = rng.randf_range(-1.0, 1.0))
		ok(sane, "%s: 3 min of storm stays sane" % id)
		ok(absf(boat.pitch) < 0.6 and absf(boat.roll) < 0.6, "%s: attitude bounded" % id)
		Ocean.set_storm(0.0)
		# hull scale maps into the skiff's unit lines for the water mask
		var bow_w := boat.hull_xform() * Vector3(0, 0, Boat.BOW_Z)
		ok(bow_w.distance_to(boat.to_global(Vector3(0, 0, Boat.BOW_Z * boat.hs.z))) < 0.01, "%s: hull transform scales the lines" % id)
		boat.queue_free()
	ok(speeds["goeland"] > speeds["sterne"] * 1.15, "Goéland faster than the Sterne (%.1f vs %.1f)" % [speeds["goeland"], speeds["sterne"]])
	ok(speeds["vigie"] > speeds["sterne"] and speeds["vigie"] < 14.0, "Vigie speed sensible (%.1f)" % speeds["vigie"])
	# collisions with the biggest hull
	Game.reset_state()
	Game.state["owned"] = Game.BOAT_ORDER.duplicate()
	var big := Boat.new()
	big.boat_id = "vigie"
	big.world = world
	add_child(big)
	var pen := 0
	for isl in [Terrain.ISLANDS[1], Terrain.ISLANDS[4], Terrain.ISLANDS[7]]:
		var c: Vector2 = isl["pos"]
		var start := c + Vector2(1, 0) * (float(isl["r"]) * 1.6 + 40.0)
		if Terrain.height(start.x, start.y) > -2.0:
			continue
		big.place(Vector3(start.x, 0, start.y), atan2(c.x - start.x, c.y - start.y))
		big.throttle_input = 1.0
		for i in 2400:
			Ocean.advance(1.0 / 60.0)
			big.simulate(1.0 / 60.0)
			if Terrain.height(big.global_position.x, big.global_position.z) > -0.2:
				pen += 1
				break
	ok(pen == 0, "the Vigie never enters land (%d)" % pen)
	big.queue_free()
	Game.reset_state()

func test_zones(world: Node3D) -> void:
	var lhp := {}
	for id in world.lighthouses:
		var p: Vector3 = world.lighthouses[id].global_position
		lhp[id] = Vector2(p.x, p.z)
	var vesper: Vector2 = Terrain.island_by_id("vesper")["pos"]
	ok(CreatureDirector.squid_danger(vesper + Vector2(0, -300), 1.0, 1.0, 1.0, [], lhp, false) == 0.0, "the port is always safe")
	ok(CreatureDirector.shark_danger(vesper + Vector2(0, -300), 1.0, 1.0, [], lhp) == 0.0, "no sharks at the port")
	ok(CreatureDirector.squid_danger(Vector2(0, 250), 0.0, 0.0, 0.0, [], lhp, false) > 0.5, "she guards the Œil")
	var lit_all: Array = Game.LIGHTHOUSE_ORDER.duplicate()
	var veuve: Vector2 = lhp["veuve"]
	ok(CreatureDirector.squid_danger(veuve + Vector2(0, 120), 1.0, 1.0, 1.0, lit_all, lhp, false) == 0.0, "a lit lighthouse keeps her away")
	var reef: Vector2 = Terrain.island_by_id("recif")["pos"]
	ok(CreatureDirector.shark_danger(reef + Vector2(250, 0), 0.0, 0.0, [], lhp) > 0.3, "sharks around the Récif")
	ok(CreatureDirector.squid_danger(Vector2(-300, 650), 0.0, 0.0, 0.0, [], lhp, true) < 0.1, "calm day near the coasts after the finale: quiet")
	for id in Game.WRECKS:
		var wp: Vector2 = Game.WRECKS[id]["pos"]
		ok(Terrain.height(wp.x, wp.y) < -5.0, "wreck in open water: " + id)

func _director(world: Node3D, boat: Boat) -> CreatureDirector:
	var d := CreatureDirector.new()
	d.boat = boat
	d.world = world
	add_child(d)
	d.enabled = false
	return d

func test_shark(world: Node3D) -> void:
	Game.reset_state()
	var boat := _make_boat(world)
	boat.place(Vector3(250, 0, 520), 0.0)
	ok(not CreatureDirector.near_port(Vector2(250, 520)) and Terrain.height(250, 520) < -8.0, "shark test spot: open sea")
	var d := _director(world, boat)
	var hits := [0]
	var seen := [0]
	d.boat_hit.connect(func(dmg, src):
		ok(dmg >= 8.0 and dmg <= 14.0 and src == "shark", "shark damage in range")
		hits[0] += 1)
	d.creature_seen.connect(func(k): seen[0] += 1)
	var s := Shark.new()
	s.director = d
	s.boat = boat
	d.add_child(s)
	s.spawn(Vector3(250, 0, 560), 5)
	d.sharks.append(s)
	var sane := true
	var on_land := 0
	for i in 60 * 60:
		Ocean.advance(1.0 / 60.0)
		boat.simulate(1.0 / 60.0)
		s._process(1.0 / 60.0)
		var p := s.global_position
		if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)):
			sane = false
			break
		if Terrain.height(p.x, p.z) > -1.0:
			on_land += 1
		if s.done:
			break
	ok(sane, "shark position stays finite")
	ok(on_land == 0, "shark never swims onto land")
	ok(seen[0] == 1, "shark spots the boat once")
	ok(hits[0] >= 1 and hits[0] <= 3, "shark attacks, then gives up (%d hits)" % hits[0])
	# a harpoon hit kills it, it sinks belly up
	s.state = Shark.S.STALK
	s.take_damage(70.0, boat.global_position)
	ok(s.state == Shark.S.DEAD, "shark dies from heavy damage")
	for i in 60 * 16:
		s._process(1.0 / 60.0)
	ok(s.done, "dead shark sinks and is removed")
	d.queue_free()
	boat.queue_free()

func test_squid(world: Node3D) -> void:
	Game.reset_state()
	var boat := _make_boat(world)
	boat.place(Vector3(0, 0, 260), 0.0) # her waters, near the Œil
	var d := _director(world, boat)
	var dmg_total := [0.0]
	var grips := [0]
	d.boat_hit.connect(func(dmg, src): dmg_total[0] += dmg)
	d.grip_changed.connect(func(on):
		if on:
			grips[0] += 1)
	d.spawn_squid()
	var q: GiantSquid = d.squid
	ok(q != null, "squid spawns")
	var states := {}
	var sane := true
	for i in 60 * 150:
		Ocean.advance(1.0 / 60.0)
		# the player tries to flee when gripped
		boat.throttle_input = 1.0 if q.state == GiantSquid.S.GRAB else 0.2
		boat.steer_input = 0.8 if q.state == GiantSquid.S.GRAB else 0.0
		boat.simulate(1.0 / 60.0)
		q._process(1.0 / 60.0)
		states[q.state] = true
		var p := q.global_position
		if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)) or not _assert_sane(boat, "squid fight"):
			sane = false
			break
		if q.done:
			break
	ok(sane, "squid encounter stays sane")
	ok(states.has(GiantSquid.S.SURFACE) and states.has(GiantSquid.S.CHASE), "squid surfaces and chases")
	ok(dmg_total[0] > 10.0 and dmg_total[0] < 100.0, "squid hurts but an unarmed Sterne survives one encounter (%.0f dmg)" % dmg_total[0])
	ok(q.done or q.state == GiantSquid.S.RETREAT, "squid gives up eventually (patience)")
	ok(boat.drag_extra == 0.0 and boat.heave_offset == 0.0, "grip released")
	# weapon damage makes her retreat
	d.squid = null
	q.queue_free()
	d.spawn_squid()
	var q2: GiantSquid = d.squid
	var repelled := [false]
	d.squid_repelled.connect(func(): repelled[0] = true)
	q2.state = GiantSquid.S.CHASE
	for k in 3:
		q2.take_damage(75.0, boat.global_position)
	ok(q2.state == GiantSquid.S.RETREAT and repelled[0], "three cannon shells repel her")
	d.clear_all()
	d.queue_free()
	boat.queue_free()

func test_weapons(world: Node3D) -> void:
	Game.reset_state()
	Game.state["owned"] = ["sterne", "dogue", "vigie"]
	for id in ["dogue", "vigie"]:
		Game.state["active"] = id
		var boat := Boat.new()
		boat.boat_id = id
		boat.world = world
		add_child(boat)
		boat.place(Vector3(-300, 0, 600), 0.0)
		var d := _director(world, boat)
		var w := Weapons.new()
		w.director = d
		add_child(w)
		w.setup(boat)
		ok(w.kind == Game.weapon_id(id), "%s: weapon kind" % id)
		var s := Shark.new()
		s.director = d
		s.boat = boat
		d.add_child(s)
		s.spawn(Vector3(-300, 0, 625), 3)
		s.state = Shark.S.PATROL
		s.speed = 0.0
		d.sharks.append(s)
		w._process(1.0 / 60.0)
		ok(w.target == s, "%s: target acquired ahead" % id)
		ok(w.can_fire() and w.fire(), "%s: fires" % id)
		ok(not w.can_fire(), "%s: reloading after a shot" % id)
		var hit := [false]
		w.impact.connect(func(k, h, pos):
			if h:
				hit[0] = true)
		for i in 300:
			for c in get_children():
				if c is Weapons.Projectile:
					c._process(1.0 / 60.0)
			s.global_position = Vector3(-300, Ocean.height(-300, 625) - 0.35, 625)
		ok(hit[0] and s.hp < Shark.MAX_HP, "%s: projectile hits a still shark" % id)
		# behind the boat: out of the arc for the harpoon
		if id == "dogue":
			s.hp = Shark.MAX_HP
			s.state = Shark.S.PATROL
			s.global_position = Vector3(-300, 0, 570)
			w.reload = 0.0
			w._process(1.0 / 60.0)
			ok(w.target == null, "harpoon cannot shoot astern")
		w.queue_free()
		d.queue_free()
		boat.queue_free()
	# flare scares sharks
	Game.reset_state()
	var b2 := _make_boat(world)
	b2.place(Vector3(-300, 0, 600), 0.0)
	var d2 := _director(world, b2)
	var w2 := Weapons.new()
	w2.director = d2
	add_child(w2)
	w2.setup(b2)
	var s2 := Shark.new()
	s2.director = d2
	s2.boat = b2
	d2.add_child(s2)
	s2.spawn(Vector3(-300, 0, 620), 4)
	s2.state = Shark.S.CHARGE
	d2.sharks.append(s2)
	ok(w2.kind == "flare" and w2.fire(), "the Sterne fires a flare")
	ok(s2.state == Shark.S.FLEE, "flare scares the shark")
	for c in get_children():
		if c is Weapons.Flare:
			for i in 900:
				c._process(1.0 / 60.0)
	w2.queue_free()
	d2.queue_free()
	b2.queue_free()
	Game.reset_state()

func test_salvage(world: Node3D) -> void:
	Game.reset_state()
	var boat := _make_boat(world)
	var sv := Salvage.new()
	sv.boat = boat
	add_child(sv)
	sv.build()
	var got := {}
	sv.reward.connect(func(k, amount, pos):
		ok(amount > 0, "reward positive")
		got[k] = int(got.get(k, 0)) + amount)
	for c in sv.crates:
		ok(Terrain.height(c["pos"].x, c["pos"].z) < -5.0, "crate in open water")
	# sail onto a crate
	var c0: Dictionary = sv.crates[0]
	boat.place(c0["pos"], 0.0)
	sv._process(1.0 / 60.0)
	ok(got.has("crate") and not c0["alive"], "crate picked up")
	# stop in a shoal
	var sh: Dictionary = sv.shoals[0]
	boat.place(sh["pos"] + Vector3(3, 0, 0), 0.0)
	for i in 60 * 5:
		sv._process(1.0 / 60.0)
	ok(got.has("fish"), "fish caught after a few seconds in a shoal")
	# search a wreck once
	var wp: Vector3 = sv.wrecks["elme"]["pos"]
	boat.place(wp + Vector3(8, 0, 0), 0.0)
	for i in 60 * 4:
		sv._process(1.0 / 60.0)
	ok(got.has("wreck") and (Game.state["wrecks"] as Array).has("elme"), "wreck searched")
	var before: int = got["wreck"]
	for i in 60 * 4:
		sv._process(1.0 / 60.0)
	ok(got["wreck"] == before, "a wreck pays only once")
	sv.queue_free()
	boat.queue_free()
	Game.reset_state()

func test_ui() -> void:
	Game.reset_state()
	Game.add_coins(2000)
	var hud: CanvasLayer = load("res://scripts/hud.gd").new()
	add_child(hud)
	ok(hud.shipyard != null and hud.fire_button != null and hud.hull_bar != null, "HUD builds the 1.1 widgets")
	hud.shipyard.main = self
	hud.shipyard.refresh()
	ok(hud.shipyard._cards.get_child_count() == Game.BOAT_ORDER.size(), "shipyard lists every boat")
	hud.set_weapon("Canon", true, 0.5, true)
	hud.set_hull(0.3)
	hud.set_work("Pêche", 0.5)
	hud.alert("test")
	ok(load("res://scripts/main.gd") != null, "main.gd compiles")
	hud.queue_free()
	Game.reset_state()

# stand-ins for main.gd when the shipyard UI is tested alone
func ui_click() -> void:
	pass
func shipyard_buy(id: String) -> bool:
	return Game.buy_boat(id)
func shipyard_select(id: String) -> bool:
	return Game.select_boat(id)
func shipyard_upgrade(kind: String) -> bool:
	return Game.buy_upgrade(Game.active_boat(), kind)
func shipyard_repair() -> bool:
	return Game.repair()
