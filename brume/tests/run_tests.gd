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
