extends SceneTree
## Planche de contrôle d'une bête : dos (vue du jeu), face, trois quarts, nuit, attaque, marche et course en images.
## xvfb-run -a godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 480x360 -s tests/visual/fauna_capture.gd -- echo ecorche cerf...
## « troupeau » : une harde et une meute. Images dans $CAPTURE_DIR (défaut user://captures).
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var tiles: Array[Image] = []
const MONSTERS := ["echo", "ecorche", "corbeau_mere"]

func _initialize() -> void:
	run.call_deferred()

func night(on: bool) -> void:
	env.background_color = Color("0a0e15") if on else Color("7d8790")
	env.ambient_light_color = Color("51617d") if on else Color("aebccc")
	env.ambient_light_energy = 0.75 if on else 0.5
	sun.light_color = Color("9db6e0") if on else Color("fff0d8")
	sun.light_energy = 0.9 if on else 1.0

func shot(from: Vector3, at: Vector3) -> void:
	cam.look_at_from_position(from, at)
	var d := (from - at).normalized()
	sun.look_at_from_position(Vector3.ZERO, -Vector3(d.z * -0.6 + d.x * 0.5, 0.95, d.x * 0.6 + d.z * 0.5))
	for i in 2: await process_frame
	var im := root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	tiles.append(im)

func go(b: Node3D, speed: float, secs: float, move := true) -> void:
	var n := int(secs * 60.0)
	for i in n:
		if move: b.position.z -= speed / 60.0
		b.animate(1.0 / 60.0, speed, 0.0, i / 60.0, 0.0, 0.0, 0.0)

func sheet(name: String) -> void:
	var cols := 5
	var w := tiles[0].get_width(); var h := tiles[0].get_height()
	var out := Image.create(w * cols, h * int(ceil(float(tiles.size()) / cols)), false, Image.FORMAT_RGB8)
	for i in tiles.size(): out.blit_rect(tiles[i], Rect2i(0, 0, w, h), Vector2i(i % cols * w, i / cols * h))
	var dir := OS.get_environment("CAPTURE_DIR")
	if dir == "": dir = ProjectSettings.globalize_path("user://captures")
	DirAccess.make_dir_recursive_absolute(dir)
	out.save_jpg(dir.path_join(name + ".jpg"), 0.9)
	print("planche ", dir.path_join(name + ".jpg"))
	tiles.clear()

func make(name: String) -> Node3D:
	var b: Node3D
	if name in MONSTERS:
		b = load("res://kit/beasts/%s.gd" % name).new()
	else:
		b = load("res://kit/beasts/faune.gd").new()
		b.kind = name
	root.add_child(b)
	return b

func one(name: String) -> void:
	var b := make(name)
	await process_frame
	var big: bool = name in MONSTERS
	var bb: AABB = b.body.mesh.get_aabb()
	var k: float = 1.0 if big else maxf(bb.size.length() / 3.1, 0.16)
	var c := Vector3(0, bb.size.y * 0.42, 0)
	var walk: float = 1.7 if big else {"lapin": 0.8, "corbeau": 0.3, "sanglier": 0.9}.get(name, 1.1)
	var run_: float = 6.2 if big else {"lapin": 6.5, "loup": 6.8, "sanglier": 6.0, "corbeau": 7.0}.get(name, 8.0)
	go(b, 0.0, 1.5)
	var p := func(v: Vector3) -> Vector3: return b.position + v * k
	if big: await shot(b.position + Vector3(0.84, 2.3, 4.5), b.position + Vector3(0.5, 1.35, 0))
	else: await shot(p.call(Vector3(1.4, 1.5, 3.4)), b.position + c)
	await shot(p.call(Vector3(-0.9, 1.5, -4.4)), b.position + c + Vector3(0, 0.15, -0.2) * k)
	await shot(p.call(Vector3(-3.2, 1.3, -2.8)), b.position + c)
	await shot(p.call(Vector3(-1.2, 1.55, -2.4)), b.position + Vector3(0, bb.size.y * 0.55, bb.position.z * 0.55))
	night(true)
	await shot(p.call(Vector3(-2.0, 1.2, -3.6)), b.position + c)
	night(false)
	for v in [walk, run_]:
		if name == "corbeau" and v > 1.0: b.fly = 1.0
		go(b, v, 1.6)
		for i in 5:
			await shot(b.position + Vector3(4.6 * k, 0.9 * k + b.lift_y() if not big else 1.2, 0), b.position + c + Vector3(0, b.lift_y() if not big else 0.0, 0))
			go(b, v, (0.17 if v == walk else 0.075) * (1.0 if big else clampf(k * 1.4, 0.5, 1.2)))
	if big:
		go(b, 0.0, 0.8)
		b.strike()
		for i in 5:
			go(b, 0.0, 0.11)
			await shot(b.position + Vector3(4.2, 1.3, -1.6), b.position + Vector3(0, 1.1, -0.4))
	b.queue_free()
	await process_frame
	sheet(name)

func herd() -> void:
	var L := []
	for d in [["cerf", 0, 0, 0.4], ["biche", 2.4, -0.8, 1.2], ["biche", -2.2, 0.6, -0.7], ["biche", 1.2, 2.2, 2.6], ["loup", -4.4, -2.6, -0.8], ["sanglier", 4.4, 1.4, 1.9], ["lapin", -0.9, -2.4, 0.9], ["corbeau", 0.4, -2.8, 2.2], ["corbeau", 1.1, -2.6, -0.4]]:
		var b := make(d[0])
		b.position = Vector3(d[1], 0, d[2]); b.rotation.y = d[3]
		L.append(b)
	await process_frame
	for i in 240:
		for b in L: b.animate(1.0 / 60.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
	await shot(Vector3(-1.5, 2.0, -9.0), Vector3(0, 0.8, 0)); await shot(Vector3(7.0, 1.6, -4.5), Vector3(0, 0.8, 0)); await shot(Vector3(-0.2, 0.7, -5.0), Vector3(0.1, 0.45, -2.0))
	await shot(Vector3(14, 3.0, -16), Vector3(0, 0.8, 0)); night(true); await shot(Vector3(-4.5, 1.7, -7.0), Vector3(0, 0.8, 0)); night(false)
	for b in L: b.queue_free()
	sheet("troupeau")

func run() -> void:
	var we := WorldEnvironment.new(); env = Environment.new(); we.environment = env; root.add_child(we)
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	sun = DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_max_distance = 20.0; root.add_child(sun)
	night(false)
	var f := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(200, 200); f.mesh = pm; root.add_child(f)
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color("2f2c24"); fm.roughness = 0.95; f.material_override = fm
	cam = Camera3D.new(); cam.fov = 40; root.add_child(cam); cam.current = true
	await process_frame
	var a := OS.get_cmdline_user_args()
	for n in (a if a.size() > 0 else PackedStringArray(MONSTERS + ["cerf", "biche", "sanglier", "loup", "lapin", "corbeau", "troupeau"])):
		if n == "troupeau": await herd()
		else: await one(n)
	quit()
