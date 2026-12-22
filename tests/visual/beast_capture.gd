extends SceneTree
## Captures des créatures (dos vue du jeu, profil en marche en 6 images, face, attaque, nuit).
## xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 \
##   -s tests/visual/beast_capture.gd -- sans_visage [dos profil face attaque cri nuit course]
## Les images vont dans $CAPTURE_DIR (défaut : user://captures). Aucune assertion : inspection visuelle.
const ALL := ["tisseuse", "pendu", "gorge", "mariee", "sans_visage", "grand_noye"]
var dir := ""
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var beast: Node3D
var phase := 0.0
var clock := 0.0
var k := 1.0

func _initialize() -> void:
	run.call_deferred()

func stage() -> void:
	var w := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("8b949c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a9b4c4")
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	w.environment = env
	root.add_child(w)
	sun = DirectionalLight3D.new()
	sun.light_color = Color("ffe9cf")
	sun.light_energy = 0.8
	sun.shadow_enabled = true
	root.add_child(sun)
	sun.rotation = Vector3(-0.75, 0.7, 0)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	pm.subdivide_width = 8
	pm.subdivide_depth = 8
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("38352b")
	gm.roughness = 0.95
	pm.material = gm
	ground.mesh = pm
	root.add_child(ground)
	cam = Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	cam.fov = 63.0

func night(on: bool) -> void:
	env.background_color = Color("0b0f16") if on else Color("8b949c")
	env.ambient_light_color = Color("5c7396") if on else Color("a9b4c4")
	env.ambient_light_energy = 0.42 if on else 0.4
	sun.light_color = Color("9fb6e0") if on else Color("ffe9cf")
	sun.light_energy = 0.55 if on else 0.8

## Avance la créature sans rendre : pas fixes de 1/60 s.
func go(seconds: float, speed: float) -> void:
	var n := int(seconds * 60.0)
	for i in n:
		var dt := 1.0 / 60.0
		beast.position.z -= speed * dt
		phase = fmod(phase + dt * (3.0 + speed * 1.9), TAU)
		clock += dt
		beast.animate(dt, speed, phase, clock, 0.0, clampf(-speed * 0.012, -0.14, 0.0), 0.0)

func view(from: Vector3, to: Vector3, fov := 45.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(beast.position + from * k, beast.position + to * k)

func grab() -> Image:
	for i in 3:
		await process_frame
	return root.get_texture().get_image()

func save(name: String) -> void:
	var img := await grab()
	img.save_jpg(dir.path_join(name + ".jpg"), 0.9)
	print("capture ", name)

func strip(name: String, imgs: Array, cols := 3) -> void:
	var a: Image = imgs[0]
	var w := a.get_width() / 2
	var h := a.get_height() / 2
	var out := Image.create(w * cols, h * int(ceil(float(imgs.size()) / cols)), false, Image.FORMAT_RGB8)
	for i in imgs.size():
		var m: Image = imgs[i]
		m.convert(Image.FORMAT_RGB8)
		m.resize(w, h, Image.INTERPOLATE_LANCZOS)
		out.blit_rect(m, Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
	out.save_jpg(dir.path_join(name + ".jpg"), 0.9)
	print("capture ", name)

func run() -> void:
	dir = OS.get_environment("CAPTURE_DIR")
	if dir == "":
		dir = ProjectSettings.globalize_path("user://captures")
	DirAccess.make_dir_recursive_absolute(dir)
	stage()
	var args := Array(OS.get_cmdline_user_args())
	var names := args.filter(func(a): return a in ALL)
	var what := args.filter(func(a): return not a in ALL)
	if names.is_empty():
		names = ALL
	for n in names:
		if not ResourceLoader.exists("res://kit/beasts/%s.gd" % n):
			continue
		beast = load("res://kit/beasts/%s.gd" % n).new()
		root.add_child(beast)
		beast.position = Vector3.ZERO
		k = {"grand_noye": 4.2, "tisseuse": 1.35}.get(n, 1.0)
		await shots(n, what)
		beast.queue_free()
		await process_frame
	quit()

func shots(n: String, what: Array) -> void:
	var all := what.is_empty()
	var v := 1.7 if k > 2.0 else 2.6
	var fast := 3.7 if k > 2.0 else 6.2
	go(1.0, 0.0)
	if all or "dos" in what:
		# Caméra du jeu : épaule droite, 4,5 m derrière, 1,76 m de haut.
		go(1.3, v)
		cam.fov = 63.0
		cam.position = beast.position + (Vector3(0.84, 1.76, 0) + Basis(Vector3.RIGHT, -0.145) * Vector3(0, 0, 4.5)) * (k if k > 2.0 else 1.0)
		cam.rotation = Vector3(-0.145, 0, 0)
		await save(n + "_dos")
	if all or "profil" in what:
		var im := []
		for i in 6:
			go(0.13 if k < 2.0 else 0.75, v)
			view(Vector3(5.2, 1.5, 0), Vector3(0, 1.1, 0), 36)
			im.append(await grab())
		strip(n + "_profil", im)
	if all or "course" in what:
		go(1.0, fast)
		var im := []
		for i in 6:
			go(0.07 if k < 2.0 else 0.35, fast)
			view(Vector3(5.2, 1.5, 0), Vector3(0, 1.1, 0), 36)
			im.append(await grab())
		strip(n + "_course", im)
	if all or "face" in what:
		go(1.4, 0.0)
		view(Vector3(-1.3, 1.5, -3.6), Vector3(0, 1.1, -0.4), 40)
		await save(n + "_face")
		view(Vector3(2.6, 2.3, 3.2), Vector3(0, 1.1, 0), 40)
		await save(n + "_trois_quarts")
	if all or "gros" in what:
		var hd: Vector3 = beast.pose[beast.ix["tete"]].origin / k
		view(hd + Vector3(-0.42, 0.02, -1.25), hd + Vector3(0, 0.0, -0.05), 32)
		await save(n + "_gros")
	if all or "attaque" in what:
		var im := []
		beast.strike()
		for d in [0.09, 0.08, 0.05, 0.05, 0.12, 0.22]:
			go(d, 0.0)
			view(Vector3(-4.2, 1.7, -2.6), Vector3(0, 1.1, -0.5), 38)
			im.append(await grab())
		strip(n + "_attaque", im)
		go(1.0, 0.0)
	if all or "cri" in what:
		beast.cry()
		go(0.45, 0.0)
		view(Vector3(-0.9, 1.5, -3.2), Vector3(0, 1.3, -0.6), 38)
		await save(n + "_cri")
		go(1.5, 0.0)
	if all or "nuit" in what:
		night(true)
		view(Vector3(-1.6, 1.3, -3.6), Vector3(0, 1.1, -0.2), 40)
		await save(n + "_nuit")
		night(false)
