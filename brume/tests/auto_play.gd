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

func _check(cond: bool, msg: String) -> void:
	if not cond:
		errors += 1
		printerr("CHECK FAILED: ", msg)

func _run() -> void:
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
	_check(boat.speed > 3.0, "boat accelerates (%.2f)" % boat.speed)
	var acc := 0.0
	for i in 60:
		await get_tree().process_frame
		acc += Performance.get_monitor(Performance.TIME_PROCESS)
	print("PERF script process ms/frame: %.2f" % (acc / 60.0 * 1000.0))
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
