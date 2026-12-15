extends Node
## CPU microbenchmark of the per-frame hot paths (run: godot --headless --path . res://tests/microbench.tscn)
func _ready() -> void:
	await get_tree().process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while not main.ready_done:
		await get_tree().process_frame
	main._start_game(false)
	for k in 30:
		await get_tree().process_frame
	var boat: Node = main.boat
	var t := Time.get_ticks_usec()
	for i in 1000:
		Ocean.height(float(i) * 0.37, 12.0)
	print("MB Ocean.height us/call: %.1f" % ((Time.get_ticks_usec() - t) / 1000.0))
	t = Time.get_ticks_usec()
	for i in 1000:
		Ocean.normal(float(i) * 0.37, 12.0)
	print("MB Ocean.normal us/call: %.1f" % ((Time.get_ticks_usec() - t) / 1000.0))
	t = Time.get_ticks_usec()
	for i in 200:
		boat.simulate(1.0 / 60.0)
	print("MB boat.simulate us/call: %.1f" % ((Time.get_ticks_usec() - t) / 200.0))
	for n: Node in [main.wake, main.weather, main.hud, main.rig, main.audio, main.water]:
		t = Time.get_ticks_usec()
		for i in 200:
			n._process(1.0 / 60.0)
		print("MB %s._process us/call: %.1f" % [n.get_script().resource_path.get_file(), (Time.get_ticks_usec() - t) / 200.0])
	var sailor: Node = boat.find_child("*Sailor*", true, false)
	for c in boat.get_children():
		if c.get_script() and c.get_script().resource_path.ends_with("sailor.gd"):
			sailor = c
	if sailor:
		t = Time.get_ticks_usec()
		for i in 200:
			sailor._process(1.0 / 60.0)
		print("MB sailor._process us/call: %.1f" % ((Time.get_ticks_usec() - t) / 200.0))
	var bt := 0
	t = Time.get_ticks_usec()
	for i in 200:
		for b in get_tree().get_nodes_in_group("bottles"):
			b._process(1.0 / 60.0)
			bt += 1
	print("MB bottles (all) us/frame: %.1f (%d)" % [(Time.get_ticks_usec() - t) / 200.0, bt / 200])
	t = Time.get_ticks_usec()
	for i in 200:
		main._process(1.0 / 60.0)
	print("MB main._process us/call: %.1f" % ((Time.get_ticks_usec() - t) / 200.0))
	get_tree().quit()
