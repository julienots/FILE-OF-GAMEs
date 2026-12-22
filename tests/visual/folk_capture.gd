extends SceneTree
## Habitants en situation (manoir, chaumière, guet, chasseurs, ville, victimes) réunis sur une planche.
## CAPTURE=planche.jpg VUES=lire,canape,... (vide = toutes) xvfb-run godot --rendering-driver opengl3 -s tests/visual/folk_capture.gd
const CELL := Vector2i(480, 400)
var g
var cam: Camera3D

func _initialize() -> void:
	run.call_deferred()

func shot(from: Vector3, to: Vector3) -> Image:
	g.player.position = from + Vector3(0, -100, 0)
	cam.look_at_from_position(from, to)
	for i in 4: await process_frame
	cam.make_current()
	await process_frame
	var img := root.get_texture().get_image()
	if img.get_size() != CELL: img.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	return img

func run() -> void:
	g = load("res://hunt/hunt.tscn").instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	g.ready_to_save = false
	g.lore.seen = true
	g.ui.dispatch("play")
	g.ui.visible = false
	g.player.set_physics_process(false)
	cam = Camera3D.new()
	cam.fov = 50
	cam.far = 40
	root.add_child(cam)
	var lamp := OmniLight3D.new()
	lamp.light_energy = float(OS.get_environment("LAMPE")) if OS.get_environment("LAMPE") != "" else 0.5
	lamp.omni_range = 6.0
	cam.add_child(lamp)
	g.air.clock = 14.0
	g.air._illuminate()
	var man = g.manor
	var out := []
	var want := OS.get_environment("VUES")
	var names := want.split(",") if want != "" else PackedStringArray(["lire", "canape", "piano", "fauteuil", "diner_0", "bureau", "table_cuisine", "coiffeuse", "lit0", "lit2", "lit5", "chaumiere", "mort", "guet", "chasseur", "garde", "ville"])
	var folk: Array = g.village.residents.filter(func(r): return g.village.is_manor(r["house"]))
	g.village.set_process(false)
	for n in names:
		var from: Vector3
		var to: Vector3
		if man.SPOTS.has(n):
			var r: Dictionary = folk[out.size() % folk.size()]
			var sp: Array = man.SPOTS[n]
			r["state"] = "home"
			r["act"] = n
			r["path"] = []
			r["lp"] = sp[0]
			r["ly"] = sp[1]
			r["sit"] = 1.0 if sp[2] == "sit" else 0.0
			man._apply(r)
			r["model"].human.pose_now()
			var b: Basis = r["model"].global_basis
			to = r["model"].global_position + Vector3.UP * 0.65
			from = to + b * Vector3(-1.25 if n in ["lire", "coiffeuse", "piano"] else 1.25, 0.55, -1.0 if n != "piano" else 0.7)
		elif n.begins_with("lit"):
			var r: Dictionary = folk[int(n.right(1))]
			r["state"] = "sleep"
			man.place(r)
			to = r["model"].global_transform * Vector3(0, 0.1, -0.85)
			from = to + (r["model"].global_basis * Vector3(1.0 if int(n.right(1)) != 1 else -1.0, 1.2, 1.2))
		elif n == "chaumiere":
			var r: Dictionary = g.village.residents.filter(func(q): return not g.village.is_manor(q["house"]))[0]
			r["state"] = "sleep"
			g.village._place(r)
			to = r["model"].global_transform * Vector3(0, 0.1, -0.85)
			from = to + (r["model"].global_basis * Vector3(1.5, 1.1, 0.9))
		elif n == "mort":
			var r: Dictionary = g.village.residents.filter(func(q): return not g.village.is_manor(q["house"]))[1]
			r["model"].visible = true
			r["pos"] = Vector3(2, 0, 20)
			r["yaw"] = 0.4
			r["state"] = "dead"
			g.village._bleed(r, false)
			g.village._lay_dead(r)
			g.GORE.dismember(g.village, r["pos"], Vector3.RIGHT, 7, r["model"].human)
			to = r["pos"] + Vector3(0, 0.1, -0.5)
			from = to + Vector3(1.8, 1.7, 1.5)
			for i in 12: await create_timer(0.1).timeout
		else:
			var w: Dictionary = {"guet": g.watch.list, "chasseur": g.hunters.list, "garde": g.town.list, "ville": g.town.list}[n][0 if n != "garde" else -1]
			w["model"].visible = true
			w["model"].set_process(true)
			to = w["model"].global_position + Vector3.UP * 1.0
			from = to + w["model"].global_basis * Vector3(0.9, 0.5, -2.2)
		out.append(await shot(from, to))
		print("vue ", n)
	var per := mini(4, out.size())
	var sheet := Image.create(CELL.x * per, CELL.y * ceili(out.size() / float(per)), false, Image.FORMAT_RGB8)
	for i in out.size():
		out[i].convert(Image.FORMAT_RGB8)
		sheet.blit_rect(out[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(i % per, i / per) * CELL)
	sheet.save_jpg(OS.get_environment("CAPTURE"), 0.9)
	quit(0)
