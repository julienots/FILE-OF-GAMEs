extends Node
## Automated play-through used for screenshots and smoke testing.
## Run: godot --path . -- --test-run [--shots=DIR] [--full]
var main: Node
var shots_dir := "user://shots"
var full := false
var errors := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots_dir = a.substr(8)
		if a == "--full":
			full = true
	DirAccess.make_dir_recursive_absolute(shots_dir)
	_run()

func _wait(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await get_tree().process_frame
		t += get_process_delta_time()
		_auto_dialogue()

func _auto_dialogue() -> void:
	var hud = main.hud
	if hud.is_dialogue_active():
		hud.dialogue_text.visible_characters = -1
		hud._advance_dialogue()

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shots_dir + "/" + name + ".png")
	print("SHOT ", name)

## Water look-dev views (debug only): same frames in normal / no-foam / reflection / foam-only,
## then a storm and a low sun.
func _water_shots(boat: Boat) -> void:
	var cam := Camera3D.new()
	cam.fov = 55.0
	boat.get_parent().add_child(cam)
	cam.current = true
	var views := {
		"w_low": [Vector3(3.0, 1.6, -4.0), Vector3(-6, -0.5, 25)],
		"w_high": [Vector3(-8.0, 9.0, -12.0), Vector3(0, 0, 6)],
	}
	var setups := [["calm", 0.36, 0.0], ["sun", 0.69, 0.0], ["storm", 0.4, 1.0]]
	for st in setups:
		main.weather.time_of_day = st[1]
		main.weather.forced_storm = st[2]
		main.weather.storm = st[2]
		await _wait(2.5)
		for k: String in views:
			for m in ([0, 2, 3, 4] if st[0] == "calm" else [0, 3]):
				main.water_mat.set_shader_parameter("dbg_mode", m)
				for f in 6:
					var tr := boat.global_transform
					cam.global_position = tr * views[k][0]
					cam.look_at(tr * views[k][1], Vector3.UP)
					await get_tree().process_frame
				await _shot("%s_%s_%d" % [k, st[0], m])
	main.water_mat.set_shader_parameter("dbg_mode", 0)
	cam.queue_free()

## Close-up views of the helmsman, the camera locked to the boat frame (debug only).
func _sailor_shots(boat: Boat) -> void:
	main.hud.throttle.value = 0.0
	await _wait(12.0)
	var cam := Camera3D.new()
	cam.fov = 40.0
	cam.near = 0.05
	boat.get_parent().add_child(cam)
	cam.current = true
	var views := {
		"s1_front34": [Vector3(1.3, 1.55, 1.3), Vector3(0, 0.85, -0.86)],
		"s2_side": [Vector3(2.6, 1.2, -0.7), Vector3(0, 0.75, -0.75)],
		"s3_back": [Vector3(-1.0, 1.8, -3.6), Vector3(0, 0.9, -0.7)],
		"s4_face": [Vector3(0.25, 1.45, 0.0), Vector3(0, 1.38, -0.86)],
		"s5_hands": [Vector3(0.75, 1.3, 0.25), Vector3(0.05, 0.85, -0.45)],
		"s6_hands_low": [Vector3(-0.6, 0.9, 0.35), Vector3(0, 0.85, -0.45)],
	}
	for k: String in views:
		for f in 40:
			var tr := boat.global_transform
			cam.global_position = tr * views[k][0]
			cam.look_at(tr * views[k][1], Vector3.UP)
			await get_tree().process_frame
		var sk: Skeleton3D = boat.sailor.skel
		for bn in ["wrist.L", "finger3-1.L", "finger3-2.L", "lowerarm02.L", "head"]:
			var gb := sk.get_bone_global_pose(sk.find_bone(bn)).basis
			print("BONE ", bn, " det ", gb.determinant(), " scale ", gb.get_scale())
		print("VIEW ", k, " boat ", boat.global_transform, " head ", sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head")).origin, " cam ", cam.global_position, " vp cam ", get_viewport().get_camera_3d().name)
		await _shot(k)
	cam.queue_free()

func _check(cond: bool, msg: String) -> void:
	if not cond:
		errors += 1
		printerr("CHECK FAILED: ", msg)

## Realism look-dev: BRUME_LOOK="chase,sun,cliff,..." (or "all") renders fixed views without the HUD.
func _look_shots(want: String) -> void:
	main._on_new_game()
	main.in_sequence = false
	main.director.enabled = false
	Game.add_coins(20000)
	# name: boat, position, yaw, camera orbit (px), hour, brume, storm, speed
	var toward := func(w: Object, a: float) -> float:
		var ang: float = (w.time_of_day - 0.25) * TAU
		return atan2(cos(ang) * 0.8, 0.45 + cos(ang) * 0.1) + a
	var views := {
		"sun": ["vigie", Vector3(250, 0, 520), 0.25, Vector2(0, 0), 0.34, 1.0, 0.25, 0.8],
		"away": ["vigie", Vector3(250, 0, 520), 2.6, Vector2(0, 0), 0.34, 1.0, 0.0, 0.8],
		"storm": ["vigie", Vector3(250, 0, 520), 0.4, Vector2(0, 0), 0.4, 1.0, 1.0, 0.7],
		"skiff": ["sterne", Vector3(250, 0, 520), 0.6, Vector2(-160, -20), 0.36, 1.0, 0.0, 1.0],
		"side": ["dogue", Vector3(250, 0, 520), 1.2, Vector2(-240, -45), 0.36, 1.0, 0.1, 0.9],
		"clear": ["goeland", Vector3(250, 0, 520), 0.8, Vector2(-120, 0), 0.4, 0.0, 0.0, 1.0],
		"dusk": ["vigie", Vector3(250, 0, 520), 0.3, Vector2(60, -10), 0.72, 0.6, 0.0, 0.6],
		"night": ["dogue", Vector3(250, 0, 520), 3.0, Vector2(0, 0), 0.95, 0.8, 0.0, 0.6],
		"cliff": ["vigie", Vector3(-600, 0, -420), 0.0, Vector2(0, 0), 0.4, 1.0, 0.0, 0.6],
		"teeth": ["dogue", Vector3(520, 0, 420), 0.0, Vector2(0, 0), 0.42, 0.5, 0.0, 0.6],
	}
	var target := {"cliff": Vector3(-880, 0, -560), "teeth": Vector3(420, 0, 260)}
	for k: String in views:
		if want != "all" and not want.split(",").has(k):
			continue
		var v: Array = views[k]
		if main.boat.boat_id != v[0]:
			main.shipyard_buy(v[0]) if not Game.owns(v[0]) else main.shipyard_select(v[0])
			await _wait(0.3)
		var w: Node = main.weather
		w.time_of_day = v[4]
		w.brume = v[5]
		w.brume_target = v[5]
		w.storm = v[6]
		w.forced_storm = v[6]
		w.wetness = smoothstep(0.25, 0.6, float(v[6]))
		var yaw: float = toward.call(w, v[2])
		if target.has(k):
			var d: Vector3 = target[k] - v[1]
			yaw = atan2(d.x, d.z)
		main.boat.controls_enabled = true
		main.boat.place(v[1], yaw)
		main.hud.throttle.value = v[7]
		main.rig.orbit_yaw = 0.0
		main.rig.orbit_pitch = 0.24
		main.rig.orbit(v[3].x, v[3].y)
		main.rig.snap()
		main.hud.visible = OS.get_environment("BRUME_HUD") != ""
		await _wait(3.5)
		await _shot("look_" + k)
		if OS.get_environment("BRUME_BENCH") != "":
			var t0 := Time.get_ticks_usec()
			for f in 60:
				await get_tree().process_frame
			print("BENCH look_%s %.1f ms" % [k, (Time.get_ticks_usec() - t0) / 60000.0])
			if OS.get_environment("BRUME_BENCH") == "2":
				await _ablation(k)
	get_tree().quit()

## What each part of the picture costs: hide one thing at a time and time 20 frames.
func _ablation(k: String) -> void:
	var trees: Array = []
	var isl: Array = []
	for n in main.world.find_children("*", "GeometryInstance3D", true, false):
		if n.layers == 2:
			trees.append(n)
		elif n.name.begins_with("Island_"):
			isl.append(n)
	var parts := {
		"mist": [main.weather.mist], "water": [main.water], "trees": trees, "islands": isl, "boat": [main.boat],
		"world": [main.world],
	}
	for p: String in parts:
		for n in parts[p]:
			n.visible = false
		await _timed(k + " without " + p)
		for n in parts[p]:
			n.visible = true
	main.weather.shadows_allowed = false
	await _timed(k + " without shadows")
	main.weather.shadows_allowed = true

func _timed(label: String) -> void:
	for f in 3:
		await get_tree().process_frame
	var t := Time.get_ticks_usec()
	for f in 20:
		await get_tree().process_frame
	print("BENCH %s %.1f ms" % [label, (Time.get_ticks_usec() - t) / 20000.0])

## Counts pure black / blown pixels near the Sterne lighthouse over time after each change of lights.
func _nan_hunt() -> void:
	main._on_new_game()
	main.in_sequence = false
	main.director.enabled = false
	main.hud.visible = false
	var w: Node = main.weather
	w.brume = 0.84
	w.brume_target = 0.84
	w.time_of_day = 0.4
	var d: Dictionary = main.world.docks["sterne"]
	main.boat.place(d["pos"], d["yaw"])
	var lh: Node3D = main.world.lighthouses["sterne"]
	lh.set_lit(true, true)
	await _wait(1.5)
	main.boat.place(d["pos"], d["yaw"])
	var cam := Camera3D.new()
	cam.fov = 60.0
	main.add_child(cam)
	cam.global_position = d["pos"] + Vector3(0, 6, 0)
	cam.look_at(lh.global_position + Vector3(0, 9, 0))
	cam.current = true
	main.rig.set_process(false)
	var omnis := get_tree().root.find_children("*", "OmniLight3D", true, false)
	var env: Environment = main.env_node.environment
	var steps := {
		"all lights": func(): pass,
		"no omni": func(): for o in omnis: o.visible = false,
		"sun scatter": func(): w.set_process(false); env.fog_sun_scatter = 0.12,
		"omni + scatter": func(): for o in omnis: o.visible = true,
		"no shadow": func(): main.sun.shadow_enabled = false,
		"no sky reflection": func(): env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED,
	}
	for k: String in steps:
		steps[k].call()
		await get_tree().create_timer(4.0).timeout
		await RenderingServer.frame_post_draw
		var n := _black_pixels()
		print("NAN %s black=%d" % [k, n])
		_check(n < 400, "no NaN-black trees with " + k)
		if k == "all lights":
			await _shot("nan_base")
	print("NAN DONE errors=", errors)
	get_tree().quit()

func _black_pixels() -> int:
	var img := get_viewport().get_texture().get_image()
	var n := 0
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			var c := img.get_pixel(x, y)
			if c.r + c.g + c.b < 0.004:
				n += 1
	return n

## First frames of a cannon shot, twice (the first use of a particle material is where faults show).
func _gun_frames() -> void:
	main._on_new_game()
	main.in_sequence = false
	main.director.enabled = false
	main.hud.visible = false
	main.weather.time_of_day = 0.38
	await _wait(1.0)
	main.boat.place(Vector3(250, 0, 520), 0.3)
	main.rig.snap()
	main.rig.orbit(-260, 15)
	await _wait(1.0)
	for shot in 2:
		Fx.smoke(main, main.boat.global_position + Vector3(0, 2, 0), Vector3(0, 0.2, 1), 1.6)
		for f in 6:
			await get_tree().process_frame
			await _shot("gun%d_%d" % [shot, f])
		await _wait(2.5)
	get_tree().quit()

func _run() -> void:
	if OS.get_environment("BRUME_GUN") != "":
		await _wait(0.5)
		await _gun_frames()
		return
	if OS.get_environment("BRUME_NAN") != "":
		await _wait(0.5)
		await _nan_hunt()
		return
	if OS.get_environment("BRUME_LOOK") != "":
		await _wait(0.5)
		await _look_shots(OS.get_environment("BRUME_LOOK"))
		return
	await _wait(3.0)
	await _shot("01_title")
	main._on_new_game()
	await _wait(9.0)
	_check(not main.in_title, "left title")
	var boat: Boat = main.boat
	main.weather.time_of_day = 0.36
	await _wait(1.0)
	await _shot("02_start_port")
	# sail out
	main.hud.throttle.value = 1.0
	await _wait(6.0)
	await _shot("03_sailing")
	if OS.get_environment("BRUME_WATER_SHOTS") != "":
		await _water_shots(boat)
		get_tree().quit()
		return
	if OS.get_environment("BRUME_SAILOR_SHOTS") != "":
		await _sailor_shots(boat)
		get_tree().quit()
		return
	if OS.get_environment("BRUME_CREATURE_SHOTS") != "":
		await _creature_shots()
		get_tree().quit()
		return
	if OS.get_environment("BRUME_NEW_SHOTS") != "":
		await _depths_shots()
		print("AUTOPLAY DONE errors=", errors)
		get_tree().quit()
		return
	_check(boat.speed > 3.0, "boat accelerates (%.2f)" % boat.speed)
	var acc := 0.0
	for i in 60:
		await get_tree().process_frame
		acc += Performance.get_monitor(Performance.TIME_PROCESS)
	print("PERF script process ms/frame: %.2f" % (acc / 60.0 * 1000.0))
	if OS.get_cmdline_user_args().has("--bench-cpu"):
		var nodes: Array[Node] = []
		for n in get_tree().root.find_children("*", "", true, false):
			if n.has_method("_process") or n.has_method("_physics_process"):
				nodes.append(n)
		var groups := {}
		for n in nodes:
			var key: String = n.get_script().resource_path.get_file() if n.get_script() else n.get_class()
			if not groups.has(key):
				groups[key] = []
			groups[key].append(n)
		for key: String in groups:
			for n: Node in groups[key]:
				n.set_process(false)
				n.set_physics_process(false)
			var a2 := 0.0
			for k in 60:
				await get_tree().process_frame
				a2 += Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
			print("BENCHCPU without %s (%d): %.2f ms" % [key, groups[key].size(), a2 / 60.0 * 1000.0])
			for n: Node in groups[key]:
				n.set_process(true)
				n.set_physics_process(true)
	if OS.get_cmdline_user_args().has("--bench"):
		for variant in ["res://shaders/water.gdshader", "res://shaders/water_lite.gdshader"]:
			main.water_mat.shader = load(variant)
			for k in 20:
				await get_tree().process_frame
			var t0 := Time.get_ticks_usec()
			for k in 40:
				await get_tree().process_frame
			print("BENCH %s frame ms: %.1f" % [variant.get_file(), (Time.get_ticks_usec() - t0) / 40000.0])
		var cases := {
			"scale_0.5": func(): get_viewport().scaling_3d_scale = 0.5,
			"water_hidden": func(): get_viewport().scaling_3d_scale = 1.0; main.water.visible = false,
			"world_hidden": func(): main.water.visible = true; main.world.visible = false,
			"shadows_off": func(): main.world.visible = true; main.weather.shadows_allowed = false; main.sun.shadow_enabled = false,
			"glow_msaa_off": func(): get_viewport().msaa_3d = Viewport.MSAA_DISABLED; main.env_node.environment.glow_enabled = false,
		}
		for c: String in cases:
			cases[c].call()
			for k in 15:
				await get_tree().process_frame
			var t1 := Time.get_ticks_usec()
			for k in 30:
				await get_tree().process_frame
			print("BENCH %s frame ms: %.1f" % [c, (Time.get_ticks_usec() - t1) / 30000.0])
		main.weather.shadows_allowed = true
	main.rig.zoom(0.5)
	main.rig.orbit(-260, -30)
	await _wait(1.2)
	await _shot("03b_close_hull")
	if OS.get_environment("BRUME_DEBUG_LAYERS") != "":
		boat.wash.visible = false
		await _wait(0.1)
		await _shot("03c_no_wash")
		main.wake.visible = false
		await _wait(0.1)
		await _shot("03d_no_wash_no_wake")
		boat.wash.visible = true
		main.wake.visible = true
	main.rig.zoom(2.0)
	main.rig.orbit(-500, 40)
	await _wait(1.5)
	await _shot("04_side_view")
	main.rig.orbit(400, -20)
	main.hud.wheel.angle = 1.5
	await _wait(4.0)
	await _shot("05_turning")
	main.hud.wheel.angle = 0.0
	main.weather.time_of_day = 0.72
	await _wait(2.0)
	await _shot("06_sunset")
	main.weather.forced_storm = 1.0
	main.weather.storm = 1.0
	main.weather.time_of_day = 0.45
	await _wait(3.0)
	await _shot("07_storm")
	main.weather.forced_storm = 0.0
	main.weather.storm = 0.0
	main.weather.time_of_day = 0.95
	await _wait(2.0)
	await _shot("08_night")
	main.weather.time_of_day = 0.4
	# teleport near Sterne dock and dock
	var d: Dictionary = main.world.docks["sterne"]
	boat.place(d["pos"] + Vector3(4, 0, 4), d["yaw"])
	main.hud.throttle.value = 0.0
	await _wait(1.0)
	main._check_docks()
	_check(main._dock_target == "sterne", "dock prompt near sterne")
	main._on_dock_pressed()
	await _wait(5.0)
	await _shot("09_lighthouse_cine")
	await _wait(14.0)
	_check(Game.is_lit("sterne"), "sterne lit")
	var keep_pos: Vector3 = main.rig.cine_pos
	var keep_look: Vector3 = main.rig.cine_look
	main.rig.cinematic = true
	main.rig._cine_blend = 1.0
	main.rig.cine_pos = d["pos"] + Vector3(0.1, 38, 0)
	main.rig.cine_look = d["pos"]
	await _wait(0.3)
	await _shot("09b_dock_top")
	main.rig.cine_pos = keep_pos
	main.rig.cine_look = keep_look
	await _shot("10_after_light")
	main.weather.time_of_day = 0.9
	main.rig.orbit(900, 0)
	await _wait(3.0)
	await _shot("11_beam_night")
	# bottle pickup
	var b = main.world.bottle_nodes[0]
	boat.place(b.rest + Vector3(2, 0, 0), 0.0)
	main.weather.time_of_day = 0.4
	await _wait(1.0)
	_check(b.collected, "bottle collected")
	# map + journal
	main.hud._on_map()
	await _wait(0.5)
	await _shot("12_map")
	main.hud._close_overlay()
	main.hud._on_journal()
	await _wait(0.5)
	await _shot("13_journal")
	main.hud._close_overlay()
	await _depths_shots()
	boat = main.boat
	# save / load round trip
	main.save()
	var lit_before := Game.lit_count()
	_check(Game.load_game(), "load_game ok")
	_check(Game.lit_count() == lit_before, "lit persists")
	if full:
		for id in ["corbeaux", "kerhaven", "recif", "veuve", "oeil"]:
			var dd: Dictionary = main.world.docks[id]
			boat.place(dd["pos"], dd["yaw"])
			await _wait(0.5)
			main._check_docks()
			main._on_dock_pressed()
			await _wait(30.0 if id == "oeil" else 22.0)
		_check(Game.state["oeil_lit"], "finale reached")
		await _shot("14_finale")
	print("AUTOPLAY DONE errors=", errors)
	get_tree().quit(1 if errors > 0 else 0)

## 1.1 "Les Profondeurs": creatures, fleet, weapons, salvage, shipyard.
func _depths_shots() -> void:
	var spot := Vector3(250, 0, 520)
	main.weather.time_of_day = 0.38
	main.weather.storm = 0.0
	main.weather.forced_storm = 0.0
	main.hud.throttle.value = 0.0
	main.boat.place(spot, 0.3)
	main.rig.snap()
	main.director.enabled = false
	await _wait(1.0)
	# a crate drifting just ahead
	var c: Dictionary = main.salvage.crates[1]
	c["pos"] = main.boat.global_position + main.boat.forward() * 9.0 + main.boat.right() * 2.0
	c["alive"] = true
	(c["node"] as Node3D).visible = true
	main.rig.orbit(-200, 10)
	await _wait(1.0)
	await _shot("15_crate")
	c["pos"] = Vector3(0, 0, 600)
	# a shark circling
	var sh := Shark.new()
	sh.director = main.director
	sh.boat = main.boat
	main.director.add_child(sh)
	sh.spawn(main.boat.global_position + main.boat.right() * 12.0 + main.boat.forward() * 4.0, 11)
	main.director.sharks.append(sh)
	await _wait(2.5)
	main.rig.orbit(300, 30)
	await _wait(1.0)
	await _shot("16_shark")
	await _look_at_creature(sh, Vector3(5, 2.2, 5))
	await _shot("16b_shark_close")
	sh.depth = -0.2 # breach for a look at the body
	sh._jaw = 1.0
	await _wait(0.1)
	await _shot("16c_shark_body")
	main.rig.cinematic = false
	_check(is_instance_valid(sh), "shark alive in scene")
	# the giant squid
	main.director.spawn_squid()
	var q: GiantSquid = main.director.squid
	_check(q != null, "squid spawned")
	q.global_position = main.boat.global_position + main.boat.right() * 14.0
	q.depth = 0.45
	q.heading = main.boat.yaw + PI * 0.5
	q._set_state(GiantSquid.S.SURFACE)
	await _wait(2.5)
	main.rig.orbit(-700, 0)
	await _wait(1.5)
	await _shot("17_squid")
	await _wait(3.0)
	await _shot("17b_squid_attack")
	await _look_at_creature(q, Vector3(-9, 6, 13))
	await _shot("17c_squid_close")
	await _wait(2.0)
	await _shot("17d_squid_close2")
	main.rig.cinematic = false
	main.director.clear_all()
	_check(main.director.squid == null, "creatures cleared")
	# the fleet: buy and show each boat
	Game.add_coins(20000)
	for id in ["goeland", "dogue", "vigie"]:
		_check(main.shipyard_buy(id), "bought " + id)
		await _wait(1.5)
		_check(main.boat.boat_id == id, "boat swapped to " + id)
		main.boat.controls_enabled = true
		main.rig.orbit(-260, 15)
		await _wait(1.5)
		await _shot("18_boat_" + id)
	# the Vigie fires its deck gun at a shark
	var target := Shark.new()
	target.director = main.director
	target.boat = main.boat
	main.director.add_child(target)
	target.spawn(main.boat.global_position + main.boat.forward() * 40.0, 2)
	target.state = Shark.S.PATROL
	main.director.sharks.append(target)
	await _wait(1.0)
	var fired: bool = main.weapons.fire()
	_check(fired, "deck gun fires")
	await _wait(0.25)
	await _shot("19_cannon")
	await _wait(2.5)
	main.director.clear_all()
	# shipyard at Port-Vesper
	var d: Dictionary = main.world.docks["vesper"]
	main.boat.place(d["pos"] + Vector3(3, 0, 3), d["yaw"])
	await _wait(0.6)
	main._check_docks()
	main._on_dock_pressed()
	await _wait(6.0)
	_check(main.hud.shipyard.visible, "shipyard opens at Port-Vesper")
	await _shot("20_shipyard")
	main.hud.shipyard.visible = false
	main.hud.shipyard.closed.emit()
	await _wait(1.0)
	_check(not main.in_sequence, "back at sea after the shipyard")
	main.shipyard_select("sterne")
	await _wait(1.0)
	# shipwreck: the hull gives way at sea, Brann fishes Mara out, back at the last port
	main.boat.place(spot, 0.0)
	await _wait(0.5)
	var purse := Game.coins()
	Game.set_hull_hp(3.0)
	main.director.boat_hit.emit(10.0, "shark")
	await _wait(8.0)
	_check(Game.coins() == purse - int(floor(purse * 0.2)), "shipwreck costs 20 %")
	_check(Game.hull_hp() > 0.0, "hull refloated")
	var vd: Dictionary = main.world.docks[String(Game.state["last_port"])]
	_check(main.boat.global_position.distance_to(vd["pos"]) < 8.0, "rescued at the last port")
	_check(not main.in_sequence, "play resumes after the shipwreck")
	await _shot("21_after_shipwreck")
	main.director.enabled = true

func _look_at_creature(c: Node3D, off: Vector3) -> void:
	main.rig.cinematic = true
	main.rig._cine_blend = 1.0
	for i in 20:
		main.rig.cine_pos = c.global_position + off
		main.rig.cine_pos.y = maxf(main.rig.cine_pos.y, Ocean.height(main.rig.cine_pos.x, main.rig.cine_pos.z) + 1.5)
		main.rig.cine_look = c.global_position
		await get_tree().process_frame

## Close looks at the creatures in game light (debug).
func _creature_shots() -> void:
	main.weather.time_of_day = 0.4
	main.hud.throttle.value = 0.0
	var spot := Vector3(250, 0, 520)
	main.boat.place(spot, 0.0)
	main.director.enabled = false
	await _wait(1.0)
	Fx.splash(main, spot + Vector3(6, 0, 6), 2.0)
	await _look_at_creature(main.boat, Vector3(-8, 5, 12))
	await _wait(0.3)
	await _shot("fx_splash")
	main.director.spawn_squid()
	var q: GiantSquid = main.director.squid
	q.global_position = spot + Vector3(16, 0, 4)
	q.depth = 0.45
	q.heading = -PI * 0.5
	q._set_state(GiantSquid.S.CHASE)
	q._attack_cd = 100.0
	for k in [["c1", Vector3(-6, 4, 14)], ["c2", Vector3(10, 7, -6)], ["c3", Vector3(0, 14, 2)]]:
		await _look_at_creature(q, k[1])
		await _wait(0.5)
		await _shot("sq_chase_" + k[0])
	q._attack_cd = 0.0
	q._rng.seed = 1
	q.global_position = spot + Vector3(9, 0, 2)
	q._set_state(GiantSquid.S.SLAM)
	await _look_at_creature(q, Vector3(-14, 6, 10))
	await _wait(0.5)
	await _shot("sq_slam_a")
	await _wait(0.45)
	await _shot("sq_slam_b")
	q._set_state(GiantSquid.S.GRAB)
	q._grab_side = 1.0
	await _wait(1.5)
	await _look_at_creature(main.boat, Vector3(-8, 5, 8))
	await _shot("sq_grab_a")
	await _look_at_creature(main.boat, Vector3(9, 4, -7))
	await _shot("sq_grab_b")
	main.director.clear_all()
	var sh := Shark.new()
	sh.director = main.director
	sh.boat = main.boat
	main.director.add_child(sh)
	sh.spawn(spot + Vector3(12, 0, 0), 3)
	main.director.sharks.append(sh)
	await _wait(1.0)
	sh.set_process(false)
	await _look_at_creature(sh, Vector3(4, 2.5, 5))
	await _shot("sh_fin")
	sh.global_position.y = Ocean.height(sh.global_position.x, sh.global_position.z) + 0.25
	sh._jaw = 1.0
	sh._animate(0.3)
	await _look_at_creature(sh, Vector3(3, 1.2, 3.5))
	await _shot("sh_body")
